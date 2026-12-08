.. _site_to_site:

Site-to-Site VPN Walkthrough
============================

This walkthrough brings up an IPsec tunnel between two eShield-Q Gateways —
**GW-A** (LAN ``10.1.1.0/24``) and **GW-B** (LAN ``10.2.2.0/24``) — so hosts on
the two LANs can reach each other securely across the internet. The same steps
apply when the far end is a third-party IKEv2 peer that supports
certificate-based authentication and CNSA-strength algorithms.
For post-quantum certificate authentication with :ref:`ML-DSA <site_to_site_mldsa>`
or :ref:`SLH-DSA <site_to_site_slh_dsa>`, each peer must support the configured
signature parameter set. See
:ref:`security_architecture` for how the gateway protects its keys and traffic.

.. image:: images/site_to_site_topology.svg
    :align: center
    :width: 100%
    :alt: LAN A (10.1.1.0/24) behind GW-A, an IPsec tunnel across the internet to GW-B, and LAN B (10.2.2.0/24) behind it

|

Before you begin
----------------

* Both gateways are deployed and reachable (see :ref:`quick_start` steps 1–4),
  and you know each gateway's **WAN public IP** (``198.51.100.10`` for GW-A and
  ``203.0.113.20`` for GW-B in the examples below).
* Cloud network rules on both WAN interfaces allow inbound **UDP 500,
  UDP 4500, and ESP (IP protocol 50)**.
* You have (or will create) a **Certificate Authority** that both gateways
  trust. Both gateway identity certificates in this walkthrough are signed by
  the same CA.

Step 1 — Create a Certificate Authority
---------------------------------------

If you do not already operate a CA, create a root CA key and certificate on a
trusted admin workstation (not on the gateways). Example OpenSSL commands and a
ready-made configuration file are in :ref:`ca_generation`:

.. code-block:: bash

    openssl req -x509 -newkey rsa:4096 -sha384 -days 3650 \
        -keyout root_key.pem -out root_cert.pem -config openssl_root.conf

Keep ``root_key.pem`` offline and secure — only the CA *certificate*
(``root_cert.pem``) is uploaded to the gateways.

Step 2 — Issue an identity certificate to each gateway
------------------------------------------------------

Repeat on **both** gateways. The private key is generated on the gateway and
never leaves it — you only download a CSR and upload the signed certificate.

**Web UI** (PKI & Secrets -> Keys & CSRs):

#. Select **New Signing Request**. Set the **Common Name** to the gateway's
   identity (for example ``gw-a.example.com``) and include the WAN public IP
   and/or DNS name in the **IP Addresses** / **DNS Names** (SAN) fields.
#. Download the CSR from the Signing Request table and sign it with your CA
   (example commands in :ref:`cert_signing`).
#. In the Signing Request table select **Actions -> Upload Signed
   Certificate**, choose the signed certificate, and set **usage** to
   ``IPSEC``.
#. Upload the CA root certificate on **PKI & Secrets -> Certificates** so
   the gateway can validate its peer.

**REST API**:

* Create the CSR: ``POST /api/certs/v1/signing_request``
* Upload the signed certificate: ``POST /api/certs/v1/signed_csr``
  (``usage: IPSEC``)
* Upload the CA certificate: ``POST /api/certs/v1/ipsec/ca``
* Verify: ``GET /api/certs/v1/ipsec/all`` and ``GET /api/certs/v1/details``

Step 3 — Permit IPsec traffic in the data plane ACLs
----------------------------------------------------

On both gateways add WAN rules permitting UDP 500/4500 and ESP to the gateway's
own WAN address, and LAN rules permitting the traffic you intend to tunnel
(start with permit-all on the LAN and tighten later if you must). The tunneled
traffic also needs **WAN** rules scoped to the two traffic selectors -- local
network to remote network on output, the reverse on input -- because the WAN
output list checks a packet before it is encrypted and the WAN input list
checks it after decryption; a tunnel with LAN rules alone establishes and
carries nothing. Add those WAN selector rules in Step 6, **after** **VPN ->
Active Sessions** shows the tunnel established: until the IPsec policy is
installed, the WAN egress relies on the ACL alone and a selector permit would
let matching traffic leave in clear (see :ref:`acl_scope`). See
:ref:`setup_acl_rules`; ready-made examples are in :ref:`example_acl_rules`.

Step 4 — Create the connection on both gateways
-----------------------------------------------

Create the connection on the Web UI **VPN -> Connections** page
(**Add Connection**). The two configurations mirror each other:

.. list-table::
   :header-rows: 1
   :widths: 30 35 35

   * - Field
     - GW-A
     - GW-B
   * - Name
     - ``to-gw-b``
     - ``to-gw-a``
   * - Remote Gateway (``remote_host``)
     - ``203.0.113.20``
     - ``198.51.100.10``
   * - Local ID
     - ``gw-a.example.com``
     - ``gw-b.example.com``
   * - Remote ID
     - ``gw-b.example.com``
     - ``gw-a.example.com``
   * - Local Certificate
     - GW-A's IPsec certificate
     - GW-B's IPsec certificate
   * - CA Certificate
     - the shared root CA
     - the shared root CA
   * - Local Traffic Selector
     - ``10.1.1.0/24``
     - ``10.2.2.0/24``
   * - Remote Traffic Selector
     - ``10.2.2.0/24``
     - ``10.1.1.0/24``

The defaults are the recommended CNSA-strength settings — IKEv2, AES-256-GCM,
ECP-384, PRF-SHA-384, MOBIKE, IKE fragmentation, and DPD — so the remaining
fields can normally be left as-is. For third-party peers that cannot meet
these, other algorithms can be selected per connection (AES-128/192 GCM or
CBC, SHA-256/512, ECP-256/521, Curve25519, MODP-2048/3072/4096).

**REST API** — the equivalent connection upload on GW-A
(``POST /api/ipsec/v1/connections``):

.. code-block:: json

    {
      "name": "to-gw-b",
      "local_host": "198.51.100.10",
      "remote_host": "203.0.113.20",
      "local_id": "C=US, O=Example, CN=gw-a.example.com",
      "remote_id": "C=US, O=Example, CN=gw-b.example.com",
      "remote_cacerts": ["CN=Example Root CA"],
      "child_sas": [
        {
          "name": "lan-to-lan",
          "local_ts": ["10.1.1.0/24"],
          "remote_ts": ["10.2.2.0/24"],
          "start_action": "start"
        }
      ]
    }

Unspecified fields take the secure defaults (IKEv2, AES-256-GCM/ECP-384 IKE
and ESP proposals, tunnel mode). Select the uploaded local certificate by its
certificate ID with ``local_id``, its CA with ``local_cacerts``, and the CA that
issues the peer's certificate with ``remote_cacerts``, which is required (IDs from
``GET /api/certs/v1/ipsec/all``). ``remote_id`` is the peer certificate's full
certificate ID.

.. _site_to_site_identity:

On a connection to a specific remote host (not ``%any``, ``0.0.0.0`` or
``::``) with certificate authentication on both peers, this gateway sends the
complete subject of its certificate as its IKE identity, with the attributes in
the order they are encoded in the certificate. On the other peer, set the identity
expected for this gateway to that distinguished name in that same order. The
certificate ID that the Web UI shows, and that ``local_id`` takes, lists the
same attributes in the reverse order, so reverse it: the certificate ID
``CN=gw-a.example.com,O=Example,C=CA`` is configured on the peer as
``C=CA, O=Example, CN=gw-a.example.com``. ``openssl x509 -in gw-a.pem -noout
-subject`` on your workstation prints the subject in the order the peer needs.
If the IPsec log shows IKE proposals agreed but certificate identity
verification failed, compare the peer's configured identity with the subject
and attribute order of the certificate actually assigned to the connection.
Keep peer identity and CA verification enabled.

For a gateway certificate with an empty subject, the gateway does not pin that
certificate and identifies itself by the name the peer asks for or, when the
peer asks for none, by its IP address. Give the certificate that name or
address as a subject alternative name. Such a certificate cannot be used for
ML-DSA or SLH-DSA authentication.

.. _site_to_site_mldsa:

Use ML-DSA certificate authentication
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Apply these steps to a named **Site-to-Site** connection with certificate
authentication on both peers:

#. In Step 2, create an **ML-DSA** CSR for each gateway that will authenticate
   with ML-DSA. Choose **ML-DSA-44**, **ML-DSA-65**, or **ML-DSA-87** as allowed
   by your policy. A gateway in CNSA-only mode accepts **ML-DSA-87**. Upload the
   signed certificate for **ipsec** usage. Import the issuing CA and any
   intermediates needed for the chain, then select the peer's trust anchor
   under **Peer CA Certificates**.
#. In **Phase 1 (IKE SA) · Authentication**, set **Local IKE Signature** to the
   parameter set of the local gateway certificate key. Set **Remote IKE
   Signature** to the parameter set of the peer certificate key. The local
   setting on each gateway matches the remote setting on the other gateway.
   Choose **Classical** for a peer that uses a classical certificate key.
#. Under **Advanced**, keep **IKE Fragmentation** enabled on both peers. The
   larger certificates and signatures travel in the IKE authentication
   exchange.
#. Save and activate the connection. Confirm it is established in
   **VPN -> Active Sessions**. The saved signature selections show the
   configured policy. To see whether authentication used ML-DSA or why it
   failed, check **IPsec Log**.

In the API, read the available parameter sets from
``GET /api/ipsec/v1/ike/signatures``. Set ``local_ike_signature`` and
``remote_ike_signature`` to the corresponding parameter sets with
``fragmentation: true``. Leave a signature field unset for a classical peer.
If a peer cannot authenticate with a required ML-DSA signature, the
connection does not fall back to classical authentication on that side.

To combine **ML-DSA-87** authentication with hybrid key exchange, configure
**ECP-384** in **IKE DH Groups** and **MLKEM1024** in **Additional Key
Exchange Methods (RFC 9370)** on both peers. In the API, select ``MLKEM1024``
in ``ike_kem_groups``.
After activation, confirm the IKE and child SAs are installed, check the
negotiated transforms in **IPsec Log**, and send traffic between the protected
networks.

.. _site_to_site_slh_dsa:

Use SLH-DSA certificate authentication
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

For a named site-to-site IPsec connection, choose **SLH-DSA** when your gateway
advertises **SLH-DSA-SHA2-128f** and the peer supports the same signature
algorithm. Create and sign an SLH-DSA certificate request for each side that
uses this algorithm. Upload the certificate for **ipsec** usage and configure
the CA and the full peer certificate identity as above. Select
**SLH-DSA-SHA2-128f** for the corresponding local and remote signature settings.
Keep **IKE Fragmentation** enabled on both peers. CNSA-only mode permits
ML-DSA-87 for post-quantum IKE signatures.

Use SLH-DSA identity certificates issued by an ECDSA CA or directly by an
SLH-DSA root. If your PKI uses an SLH-DSA intermediate and the peer's
complete chain exceeds this gateway's IKE reassembly limit, import each
intermediate on this gateway and set the peer to send only its identity
certificate, without the chain certificates. That is a setting on the peer;
this gateway has no such option, so issue this gateway's own SLH-DSA
certificate from an ECDSA CA or directly from the SLH-DSA root. Keep the trust
anchor and strict peer identity checks configured on both peers. Install the required
replacement intermediate on each peer before rolling the identity certificates
to that issuer.

If **IPsec Log** reports ``fragmented IKE message is too large``, check which
certificates the peer transmits. A full SLH-DSA chain can exceed the gateway's
65,536-byte IKE reassembly limit. Use one of the certificate profiles above.

Step 5 — Activate the connection
--------------------------------

Activate on both gateways from **VPN -> Connections -> Actions ->
Activate**, or with the REST API:

* Activate: ``POST /api/ipsec/v1/connections/loaded/<conn_name>``
* Whichever gateway you activate first reports *the connection is active, but
  the tunnel is not up*. That is expected, not an error: it is loaded and
  waiting, and activating the second gateway completes the tunnel for both.
* If the tunnel does not start on its own, force initiation from the
  **Active Sessions** page or ``POST /api/ipsec/v1/sas/initiate-child``.
  **Active Sessions -> Activate** brings up the connection's child SAs (via
  ``/api/ipsec/v1/sas/initiate-child``); ``POST /api/ipsec/v1/sas/initiate-ike``
  alone establishes only the IKE SA, with no child SA.

Step 6 — Verify
---------------

* **VPN -> Active Sessions** on either gateway shows the IKE SA
  *ESTABLISHED* with the child SA installed:

.. image:: images/UI/IPsec_Active_Sessions.png
    :align: center
    :scale: 50%

|

* **Now add the WAN selector permits** deferred from Step 3, on both
  gateways: ``10.1.1.0/24 -> 10.2.2.0/24`` on WAN output and
  ``10.2.2.0/24 -> 10.1.1.0/24`` on WAN input (mirrored on the peer). Until
  they exist the tunnel is up but carries nothing. **Prerequisite:** the cloud
  rules or an upstream firewall must already restrict this gateway's WAN
  egress to UDP 500/4500 and ESP towards the peer -- these permits persist
  across reboots, and if the tunnel ever fails to re-establish they would
  otherwise let matching traffic leave in clear (see :ref:`acl_scope`).
* Ping from a host on ``10.1.1.0/24`` to a host on ``10.2.2.0/24``.
* **Monitoring -> IPsec** byte/packet counters increase while traffic flows.
* REST API: ``GET /api/ipsec/v1/sas`` shows the SA state and traffic counters.

.. _site_to_site_keep_up:

Keeping the tunnel up
---------------------

On a connection whose Remote Gateway is an address or a host name, a Child SA
with Start Action **start** comes up when the connection is activated, and the
gateway brings the tunnel back by itself:

* when the peer stops answering, for example while it is unreachable or
  powered off, the gateway notices through dead peer detection (DPD), within a
  few minutes at the default DPD interval, and keeps trying until the peer
  answers again. Leave DPD enabled for this;
* when the peer closes the tunnel, for example while it restarts, the gateway
  re-creates it, and keeps trying while the peer is down;
* when the peer is named by a host name that does not resolve yet, the gateway
  retries until it does.

Start Action **none** waits for the peer, or for **Activate**, instead. A
connection whose Remote Gateway is ``%any`` accepts any peer and always waits
for it to connect, whatever its Start Action.

The gateway does not retry when the peer refuses the tunnel, for example
because a certificate expired or was replaced, or because the two gateways'
proposals or traffic selectors no longer match. Fix the configuration on both
gateways, then **Activate** the connection. Between gateways that authenticate
with EAP, or that assign each other virtual IP addresses, only the gateway that
first started the tunnel brings it back.

**Taking a tunnel down.** **Terminate** on the **Active Sessions** page drops
the tunnel, but a peer that keeps the tunnel up brings it back within seconds.
To keep it down, deactivate the connection: **VPN -> Connections -> Actions ->
Deactivate connection**, or ``DELETE /api/ipsec/v1/connections/loaded/<conn_name>``.
It stays down, also after a reboot, until you activate it again.

Post-quantum key exchange
-------------------------

A connection created in the Web UI already carries **ML-KEM-768** as an
additional key-exchange method on the IKE SA and the Child SA, so a tunnel
between two eShield-Q Gateways is quantum-safe as built. To go further, edit
the connection on **both** ends and either:

* select **ML-KEM-1024** (the CNSA v2.0 choice) as the additional method, or
* add a **Postquantum Preshared Key (PPK)** shared by both gateways.

Against a third-party peer that cannot negotiate RFC 9370, clear the additional
KEM on the connection or the IKE negotiation fails. Both options are described
in :ref:`post_quantum_safe_mlkem`.

If it fails
-----------

* **No response from peer** — check the cloud network rules and WAN ACLs
  (UDP 500/4500, ESP) on both sides; confirm the WAN public IPs.
* **Authentication failed** — the peer's certificate must chain to the CA you
  uploaded, and the configured **Remote ID** must match the peer certificate's
  subject/SAN. Check ``GET /api/sys/v1/logs/ipsec``.
* **Tunnel up but no traffic** — traffic selectors must mirror each other, and
  the LAN ACLs must permit the tunneled traffic; check ACL deny counters in
  **Monitoring -> System Counters (Errors)**.

* **No response from peer, and the trust store is large** — the gateway
  advertises every trusted CA in the IKE_SA_INIT exchange, at 20 bytes each.
  IKE_SA_INIT is the one IKEv2 exchange that cannot be fragmented at the IKE
  layer (RFC 7383), so a large trust set makes it an IP-fragmented datagram, and
  some firewalls and NAT devices on the path drop those. Where the crossover
  falls depends on the negotiated proposal, the address family, UDP
  encapsulation and — above all — the smallest MTU on the path, so read the
  measured size rather than a CA count. For reference, one measured exchange
  (ECP/ML-KEM at MODP-4096, UDP 4500) sat at 722 bytes with an almost empty
  store and 2001 bytes with 61 trusted CAs. Beside
  **Advertise Trusted CAs (CERTREQ)** the connection form reports how many bytes
  the trust set contributes and how large the last exchange was on the wire —
  compare that against the smallest MTU on the path to the peer (commonly 1500).
  Setting the field to **Disabled** removes the advertisement.

  Authentication is unaffected — the payload is a hint (RFC 7296) and the peer's
  certificate is still validated against the same trust anchors. Two things to
  know before disabling it:

  * The peer must send its certificate without being asked. Some peers only
    send one when they receive this advertisement, and will then fail to
    authenticate. eShield-Q Gateways always send theirs.
  * The setting also applies when this gateway initiates, and it belongs to the
    IKE configuration rather than to the identity — so connections sharing the
    same local and remote addresses and ports share one setting,
    and whichever the gateway matches first decides for all of them. Such a
    disagreement is accepted and reported, not refused: the connection form
    lists the connections involved, and a change to only one of them has an
    order-dependent effect. Make them all agree.

More cases in :ref:`troubleshooting`.
