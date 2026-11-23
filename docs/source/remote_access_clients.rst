.. _remote_access_clients:

Remote-Access Client Setup Guides
=================================

This chapter shows how to configure common VPN clients to dial in to an
eShield-Q Gateway remote-access connection. Configure the gateway side first
(:ref:`remote_access_vpn`); the examples below assume:

* Gateway address: ``vpn.example.com`` (must appear in the gateway
  certificate's Subject Alternative Name — see the note below)
* Gateway identity (``local_id`` / Remote ID on clients): ``vpn.example.com``
* An address pool attached to the connection (clients receive a virtual IP)

.. note::
   **Gateway certificate requirements for remote access.** Native clients are
   strict about the certificate the gateway presents:

   * The **SAN** must contain the exact address the client connects to
     (DNS name or IP).
   * Windows, macOS, and iOS require the **Extended Key Usage** to include
     *Server Authentication* (``serverAuth``).
   * The client must trust the **CA** that signed the gateway certificate —
     install the CA root certificate on each client device.

.. note::
   **Post-quantum key exchange and native clients.** A connection created in
   the Web UI carries ML-KEM-768 as an additional key-exchange method, and the
   gateway offers no classical-only alternative on that connection. The native
   Windows, macOS and iOS clients and FortiClient do not negotiate RFC 9370 yet,
   so for a connection those clients dial, clear the additional KEM on the
   connection (**VPN -> Connections**, IKE and Child SA key exchange fields) or
   the dial-in fails with *no matching proposal*. strongSwan 6.x clients can
   keep it (see :ref:`post_quantum_safe_mlkem`).

   Request the SAN when creating the gateway CSR (see :ref:`site_to_site`
   Step 2) and sign it as in :ref:`cert_signing`, which adds the
   ``serverAuth`` EKU these clients require.

To read back the settings a client needs (server address, identity,
authentication method, tunneled networks) from a saved connection, use
``GET /api/ipsec/v1/connections/<conn_name>/client-profile``.

.. _client_windows:

Windows 11 (native IKEv2)
-------------------------

The EAP method depends on the gateway connection's **Remote Authentication**:

* *EAP-MSCHAPv2 (local users)* — Windows' default EAP configuration (Step 2).
* *EAP-RADIUS* with an external RADIUS server — **PEAP** with inner
  EAP-MSCHAPv2, pinned to the RADIUS server's certificate (Step 2b). See
  :ref:`why <remote_access_radius_eap>`.

**Step 1 — Trust the CA.** Import the CA root certificate into the **Local
Machine -> Trusted Root Certification Authorities** store (``certlm.msc``, or
``Import-Certificate`` in PowerShell).

**Step 2 — Create the connection** (PowerShell, run as Administrator):

.. code-block:: powershell

    Add-VpnConnection -Name "eShield-Q VPN" `
        -ServerAddress "vpn.example.com" `
        -TunnelType IKEv2 `
        -AuthenticationMethod Eap `
        -EncryptionLevel Maximum `
        -RememberCredential

**Step 2b — External RADIUS: create the connection with PEAP** (instead of
Step 2). Import the root CA that signed the RADIUS server's certificate, then
create the connection with a PEAP configuration that accepts only a server
whose certificate names ``radius.example.com`` and chains to that root:

.. code-block:: powershell

    $ca = Import-Certificate -FilePath .\radius-ca.cer `
        -CertStoreLocation Cert:\LocalMachine\Root
    $thumb = $ca.Thumbprint -replace '(..)(?!$)', '$1 '
    $eap = [xml]@"
    <EapHostConfig xmlns="http://www.microsoft.com/provisioning/EapHostConfig">
      <EapMethod>
        <Type xmlns="http://www.microsoft.com/provisioning/EapCommon">25</Type>
        <VendorId xmlns="http://www.microsoft.com/provisioning/EapCommon">0</VendorId>
        <VendorType xmlns="http://www.microsoft.com/provisioning/EapCommon">0</VendorType>
        <AuthorId xmlns="http://www.microsoft.com/provisioning/EapCommon">0</AuthorId>
      </EapMethod>
      <Config xmlns="http://www.microsoft.com/provisioning/EapHostConfig">
        <Eap xmlns="http://www.microsoft.com/provisioning/BaseEapConnectionPropertiesV1">
          <Type>25</Type>
          <EapType xmlns="http://www.microsoft.com/provisioning/MsPeapConnectionPropertiesV1">
            <ServerValidation>
              <DisableUserPromptForServerValidation>true</DisableUserPromptForServerValidation>
              <ServerNames>radius.example.com</ServerNames>
              <TrustedRootCA>$thumb</TrustedRootCA>
            </ServerValidation>
            <FastReconnect>false</FastReconnect>
            <InnerEapOptional>false</InnerEapOptional>
            <Eap xmlns="http://www.microsoft.com/provisioning/BaseEapConnectionPropertiesV1">
              <Type>26</Type>
              <EapType xmlns="http://www.microsoft.com/provisioning/MsChapV2ConnectionPropertiesV1">
                <UseWinLogonCredentials>false</UseWinLogonCredentials>
              </EapType>
            </Eap>
            <EnableQuarantineChecks>false</EnableQuarantineChecks>
            <RequireCryptoBinding>false</RequireCryptoBinding>
            <PeapExtensions>
              <PerformServerValidation xmlns="http://www.microsoft.com/provisioning/MsPeapConnectionPropertiesV2">true</PerformServerValidation>
              <AcceptServerName xmlns="http://www.microsoft.com/provisioning/MsPeapConnectionPropertiesV2">true</AcceptServerName>
            </PeapExtensions>
          </EapType>
        </Eap>
      </Config>
    </EapHostConfig>
    "@
    Add-VpnConnection -Name "eShield-Q VPN" `
        -ServerAddress "vpn.example.com" `
        -TunnelType IKEv2 `
        -AuthenticationMethod Eap `
        -EapConfigXmlStream $eap `
        -EncryptionLevel Maximum `
        -RememberCredential

``DisableUserPromptForServerValidation`` makes a certificate that fails these
checks refuse the connection instead of asking the user to accept it.

**Step 3 — Raise the crypto settings.** Windows' built-in IKEv2 defaults are
weaker than the gateway connection's default proposals and will not
negotiate. Apply a custom IPsec policy matching the gateway defaults
(AES-256-GCM, SHA-384, ECP-384) — recommended over weakening the gateway
connection's proposals:

.. code-block:: powershell

    Set-VpnConnectionIPsecConfiguration -ConnectionName "eShield-Q VPN" `
        -EncryptionMethod GCMAES256 `
        -IntegrityCheckMethod SHA384 `
        -DHGroup ECP384 `
        -CipherTransformConstants GCMAES256 `
        -AuthenticationTransformConstants GCMAES256 `
        -PfsGroup ECP384 `
        -Force

**Step 4 — Connect.** Select the connection from the Windows network flyout
(or ``rasdial "eShield-Q VPN"``) and enter the username and password (the
RADIUS or local-user credentials). If MFA is configured on the RADIUS server,
answer the additional challenge when prompted.

.. _client_apple:

macOS and iOS (native IKEv2)
----------------------------

The native Apple client supports username/password (EAP-MSCHAPv2 or EAP-PEAP)
and **EAP-TLS** with a client certificate. Use EAP-MSCHAPv2 only with *local
users*. With *EAP-RADIUS* and an external RADIUS server use **EAP-PEAP**
(:ref:`why <remote_access_radius_eap>`), which needs a configuration profile
(below).

**Manual setup (macOS System Settings -> VPN, or iOS Settings -> General ->
VPN):**

#. Add a VPN configuration of type **IKEv2**.
#. **Server** — ``vpn.example.com``
#. **Remote ID** — ``vpn.example.com`` (must match the gateway certificate's
   SAN). Leave **Local ID** empty or set it to the username.
#. **Authentication** — *Username* for EAP-MSCHAPv2 (local users), or
   *Certificate* for EAP-TLS (install the client identity as a ``.p12``
   first).
#. Install and trust the CA root certificate on the device (on iOS also enable
   it under *Settings -> General -> About -> Certificate Trust Settings*).

**Managed deployment:** for fleets, distribute a ``.mobileconfig``
configuration profile (Apple Configurator or an MDM) containing the IKEv2
payload, the CA certificate, and — for EAP-TLS — the client identity. This
avoids per-device manual entry and lets you pin the exact IKE/ESP algorithms
(AES-256-GCM, SHA-384, ECP-384) in the profile. For external RADIUS, enable
EAP-PEAP in the payload's extended authentication (Apple's *IKEv2 VPN
settings* reference: EAP-PEAP uses both the certificate and the user name and
password methods) and include the root CA of the RADIUS server's certificate.

.. _client_strongswan:

Linux (strongSwan)
------------------

With strongSwan 6.x, describe the gateway in ``/etc/swanctl/swanctl.conf``.
Place the CA root certificate in ``/etc/swanctl/x509ca/``.

**Username/password, local users (EAP-MSCHAPv2):**

.. code-block:: text

    connections {
        eshield {
            remote_addrs = vpn.example.com
            vips = 0.0.0.0
            proposals = aes256gcm16-prfsha384-ecp384
            local {
                auth = eap-mschapv2
                eap_id = alice
            }
            remote {
                auth = pubkey
                id = vpn.example.com
            }
            children {
                eshield {
                    remote_ts = 0.0.0.0/0
                    esp_proposals = aes256gcm16-ecp384
                }
            }
        }
    }
    secrets {
        eap-alice {
            id = alice
            secret = "alice-password"
        }
    }

**Username/password, external RADIUS (PEAP):** also put the root CA of the
RADIUS server's certificate in ``/etc/swanctl/x509ca/``, and replace the
``local`` section with:

.. code-block:: text

    local {
        auth = eap-peap
        id = alice
        eap_id = alice
        aaa_id = radius.example.com
    }

``id`` is needed too: strongSwan looks up the password inside the tunnel by it.
``aaa_id`` is the name in the RADIUS server's certificate. It belongs in
``local``: without it, strongSwan checks that certificate against the gateway's
identity and refuses it. The client needs the ``eap-peap`` and
``eap-mschapv2`` plugins. For EAP-TTLS use ``auth = eap-ttls``; the RADIUS
server must then accept the inner EAP method the client is configured to send.

**Client certificate (EAP-TLS):** install the client certificate and key in
``/etc/swanctl/x509/`` and ``/etc/swanctl/private/``, then replace the
``local`` section with:

.. code-block:: text

    local {
        auth = eap-tls
        certs = alice-cert.pem
        id = alice@example.com
    }

Connect and verify:

.. code-block:: bash

    swanctl --load-all
    swanctl --initiate --child eshield
    swanctl --list-sas   # shows the SA and the assigned virtual IP

Set ``remote_ts`` to the split-tunnel networks pushed by your organisation, or
``0.0.0.0/0`` to send all traffic through the tunnel (the gateway narrows it
to the connection's traffic selectors).

.. _client_forticlient:

FortiClient
-----------

FortiClient sends EAP-MSCHAPv2 unless configured otherwise, which suits *local
users* only. With *EAP-RADIUS* and an external RADIUS server select
**EAP-TTLS** (inner PAP; :ref:`why <remote_access_radius_eap>`): in FortiClient
EMS 7.4.4 or later, the IPsec VPN profile's *EAP Authentication Method*; in EMS
7.4.3, ``<eap_method>2</eap_method>`` in the profile XML. This needs FortiClient
7.4.3 or later on Windows, macOS or Linux. FortiClient 7.4 for iOS and Android
has no tunneled method: use it with local users, or upgrade to 8.0. The RADIUS
server must offer EAP-TTLS with inner PAP, and the client must trust its
certificate's CA. FortiClient's documentation does not say how it
validates that certificate.

In FortiClient create a new **IPsec VPN** connection:

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - FortiClient setting
     - Value
   * - Remote Gateway
     - ``vpn.example.com``
   * - IKE Version
     - 2
   * - Authentication Method
     - Username/password (EAP) — EAP-TTLS for *EAP-RADIUS* (above), or the
       default for *EAP-MSCHAPv2 (local users)*
   * - Phase 1 proposal
     - AES-256-GCM, PRF SHA-384, DH group 20 (ECP-384)
   * - Phase 2 proposal
     - AES-256-GCM, DH group 20
   * - Mode Config
     - Enabled (receives the virtual IP from the pool)

Import the CA root certificate into the client machine's trust store so the
gateway certificate validates.

.. _radius_server_examples:

RADIUS Server Examples (gateway side)
-------------------------------------

For connections using **EAP-RADIUS**, any standards-compliant RADIUS server
works. Configure the server(s) on the gateway's **VPN -> Remote Access (RADIUS)** page (see
:ref:`remote_access_radius`). On the RADIUS side register the gateway as a
client and enable **PEAP** (inner EAP-MSCHAPv2), plus **EAP-TTLS** with inner
PAP if FortiClient connects, with a server certificate from a CA the clients
trust (:ref:`why <remote_access_radius_eap>`).

**FreeRADIUS** — register the gateway in ``clients.conf``:

.. code-block:: text

    client eshield-gw {
        ipaddr = <gateway source IP>
        secret = <shared secret configured on the gateway>
    }

and add users (``users`` file) — ``Framed-IP-Address`` optionally pins a
static virtual IP (see :ref:`remote_access_static_ip`):

.. code-block:: text

    alice   Cleartext-Password := "alice-password"
            Framed-IP-Address = 10.66.0.200

In ``mods-enabled/eap``, offer PEAP first and point the TLS settings at the
server's certificate and key and at its CA. The certificate's name is what
clients pin (``aaa_id`` on strongSwan, ``ServerNames`` on Windows):

.. code-block:: text

    default_eap_type = peap
    tls-config tls-common {
        private_key_file = ${certdir}/radius.key
        certificate_file = ${certdir}/radius.pem
        ca_file = ${cadir}/ca.pem
    }

The shipped ``eap`` module already enables PEAP with inner EAP-MSCHAPv2, and
EAP-TTLS. Its bundled certificates are examples; replace them. Reply attributes
such as ``Framed-IP-Address`` are then set inside the tunnel and do not reach
the gateway until you change ``if (0)`` to ``if (1)`` in the ``post-auth``
section of ``sites-enabled/inner-tunnel`` (the block that copies the reply to
``outer.session-state``).

**Microsoft NPS (Windows Server)** — outline:

#. Register NPS in Active Directory and add a **RADIUS Client** with the
   gateway's source IP and the shared secret.
#. Create a **Network Policy** for your VPN user group with EAP type
   **Microsoft: Protected EAP (PEAP)**, edited to use the NPS server's
   certificate and the inner method **Secured password (EAP-MSCHAP v2)**.
#. Users authenticate with their AD credentials from the Windows, Apple and
   strongSwan clients above. NPS does not offer EAP-TTLS, so FortiClient needs a
   RADIUS server that does.

**MFA:** RADIUS ``Access-Challenge`` exchanges are passed through to the
client, so challenge-based MFA (for example a one-time code prompt) works with
the native clients. Enable **RADIUS Accounting** on the gateway to send
session Start/Stop records.

Troubleshooting client connections
----------------------------------

* **Client reports a certificate / policy error** — the gateway certificate's
  SAN does not contain the server address the client used, the EKU is missing
  ``serverAuth``, or the CA is not trusted on the device.
* **IKE negotiation fails immediately (Windows)** — the custom IPsec policy
  from Step 3 was not applied; Windows offered its weak defaults.
* **Authentication fails** — confirm the connection's **Remote
  Authentication** method matches the client: EAP-MSCHAPv2 alone is for *local
  users*; with *EAP-RADIUS* the client and the RADIUS server must agree on PEAP
  or EAP-TTLS, and the client must trust the RADIUS server's certificate. Check
  ``GET /api/sys/v1/logs/ipsec``. For RADIUS, verify the shared secret and that
  the RADIUS server sees the request at all.
* **Connected but no virtual IP / no traffic** — the connection has no address
  pool attached, or the data plane ACLs block the tunneled traffic.

More cases in :ref:`troubleshooting`.
