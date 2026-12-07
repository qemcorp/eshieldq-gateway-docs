Certificates
============

.. _certificates:

Certificate Support
-------------------
The eShield-Q Gateway supports Certificate Based Authentication.

The eShield-Q Gateway enforces key-strength compliance for internally
generated and user uploaded certificates:

* RSA keys: 3072 or 4096 bits
* EC keys: P-384 or P-521
* ML-DSA keys: ML-DSA-44, ML-DSA-65 or ML-DSA-87
* SLH-DSA keys: SLH-DSA-SHA2-128f for :ref:`site-to-site IKEv2 <site_to_site_slh_dsa>`

Certificate signature hashes of SHA-384+ are recommended
(`CNSA v1.0 <https://media.defense.gov/2021/Sep/27/2002862527/-1/-1/0/CNSS%20WORKSHEET.PDF>`_);
SHA-256 signatures are accepted unless the optional CNSA-only enforcement
mode is enabled, which requires CNSA v1.0 algorithms throughout.

.. _mldsa_certs:

--------------------------------
Post-Quantum (ML-DSA) Signatures
--------------------------------
ML-DSA (`FIPS 204 <https://csrc.nist.gov/pubs/fips/204/final>`_) is a
post-quantum digital signature algorithm. The eShield-Q Gateway can generate
ML-DSA keys, sign certificate signing requests with them, and use the resulting
certificates for supported services, including the management web interface
and :ref:`site-to-site IKEv2 authentication <site_to_site_mldsa>`.

ML-DSA signs directly, without a separate signature hash, so no hash is chosen
for an ML-DSA request. The web interface hides the hash field when ML-DSA is
selected.

Under CNSA 2.0, **ML-DSA-87** is the approved parameter set. With CNSA-only
enforcement enabled, ML-DSA-44 and ML-DSA-65 are refused.

Where ML-DSA can be used:

.. list-table::
   :header-rows: 1
   :widths: 30 15 55

   * - Usage
     - ML-DSA
     - Notes
   * - Management TLS (``https_server``)
     - Yes
     - Installed alongside the classical certificate; see
       :ref:`pq_management_tls`
   * - Mutual TLS client (``https_client``)
     - Yes
     -
   * - IKE / IPsec identity (``ipsec``)
     - Yes
     - For site-to-site IKEv2, use a leaf certificate whose key matches the
       configured IKE signature parameter set. Import the issuing CA and any
       intermediate certificates needed to verify the peer's chain. See
       :ref:`site_to_site_mldsa`.
   * - Remote-access EAP server certificate
     - Yes
     - Selected on the directory (AAA) profile rather than uploaded for a
       usage. An ML-DSA certificate here forces that EAP transport to TLS 1.3,
       because ML-DSA has no TLS 1.2 signature algorithm and only one
       certificate can be configured -- so every VPN client must support both
       TLS 1.3 and ML-DSA. There is no classical fallback on this path, unlike
       management TLS.
   * - Syslog (``syslog_ca``, ``syslog_client``)
     - No
     - The syslog TLS transport is not confirmed to support ML-DSA.

For a usage that does not support ML-DSA, the gateway refuses a certificate
with an ML-DSA key or an ML-DSA signature anywhere in its chain. When choosing
an IKE signature, use the leaf certificate's public-key algorithm. The CA can
use a different supported signature algorithm.

.. _pq_management_tls:

-----------------------------------
Post-Quantum Management TLS (:443)
-----------------------------------
The management interface can present **two** server certificates at once: the
classical one (RSA or EC) and, optionally, an ML-DSA one. Which is presented is
decided per connection, from the signature algorithms the client offers:

* A web browser offers no ML-DSA signature algorithm, so it is served the
  classical certificate and is unaffected.
* A client that offers ML-DSA signature algorithms *only* -- for example a
  recent OpenSSL constrained to them -- is served the ML-DSA certificate.
* A client that offers both classical and ML-DSA algorithms may be served
  either. The choice follows the order and policy of the TLS implementations on
  both ends, not capability alone, so do not rely on a mixed offer to obtain the
  post-quantum certificate.

This is why installing an ML-DSA management certificate is safe: it is added
beside the classical one, never in place of it. The gateway **refuses** to leave
the listener holding an ML-DSA certificate alone, because no browser could then
reach the web interface.

To install one, follow the normal CSR flow (:ref:`cert_csr`) choosing **ML-DSA**
as the algorithm and ``https_server`` as the usage, then upload the signed
certificate. No extra step is needed: the gateway files it as the post-quantum
certificate automatically, based on its key.

Both certificates are listed on the Certificates page and by
``GET /api/certs/v1/tls/server-certs``.

.. note::
   Only certificates you have installed are listed. Installing an ML-DSA
   certificate is also permitted when no classical certificate has been
   uploaded, because the gateway's built-in self-signed certificate then serves
   as the classical half; that built-in certificate is not part of the
   inventory and cannot be deleted.

.. note::
   Deleting the management certificate removes **every** certificate you have
   installed for ``https_server`` -- classical and post-quantum alike, not only
   the row you selected. The gateway falls back to its built-in self-signed
   certificate until a new one is installed.


.. _cert_import:

Certificate Import
------------------

The eShield-Q Gateway allows admins to import Certificates which can be used for
authentication. The eShield-Q Gateway supports PEM formatted X509 Certificates.


--------------------------
Import using Web Interface
--------------------------
Import CAs and User Certificates using the PKI & Secrets -> Certificates:

.. image:: images/UI/Certificate_Import.png
    :align: center

|

---------------------
Import using REST API
---------------------
The REST API can be used to import Certificates:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``POST /api/certs/v1/ipsec/ca``
     - Upload an IPsec CA certificate. Only a certificate whose basicConstraints
       says ``CA:TRUE`` is accepted; any other certificate is refused with
       ``400`` and nothing is stored
   * - ``POST /api/certs/v1/ipsec/user``
     - Upload a user (end-entity) certificate. A certificate whose
       basicConstraints says ``CA:TRUE`` is refused with ``400`` and nothing is
       stored; upload it to ``/api/certs/v1/ipsec/ca`` instead
   * - ``POST /api/certs/v1/tls/client-cert``
     - Upload a certificate for HTTPS client authentication (mutual TLS)
   * - ``POST /api/certs/v1/syslog/ca``
     - Upload a CA certificate for syslog authentication


.. _cert_csr:

Certificate Signing Request (CSR)
---------------------------------

The eShield-Q Gateway supports Certificate Signing Requests (CSR) which can be used to generate
private keys local to the eShield-Q Gateway and export a CSR. The CSR can then be signed by a Certificate Authority (CA)
to generate a signed Certificate. This signed Certificate can be uploaded to the eShield-Q Gateway and used
to authenticate the eShield-Q Gateway.

This process is used in multiple scenarios including generating IPsec identity certificates,
Syslog client certificates, and HTTPS certificates for Web authentication.

Choose the key algorithm when creating the request. **RSA** and **ECDSA** take
a key size or curve. :ref:`ML-DSA <mldsa_certs>` and
:ref:`SLH-DSA <site_to_site_slh_dsa>` take a parameter set. The parameter set
determines how the request is signed. The SLH-DSA option is available for
site-to-site IPsec when the gateway advertises SLH-DSA-SHA2-128f.

To keep the private key from ever being exported from the eShield-Q Gateway,
block its export when you create the request. The gateway never blocks it for
you, and it cannot be changed after the request is created.


-----------------------
CSR using Web Interface
-----------------------
The eShield-Q Gateway Web Interface **PKI & Secrets -> Keys & CSRs** page (Signing Requests section) can be used to create CSRs and upload signed certificates:

.. image:: images/UI/Certificates_Signing_Request.png
    :align: center

|

To block the private key's export, tick **Block Private Key Export** in the
Create New CSR dialog. The Signing Request Table shows it as **Export Blocked**.

The CSR PEM formatted data is displayed in the Signing Request Table and can be downloaded then signed by a Certificate Authority.
To Upload the signed certificate to the eShield-Q Gateway, find the CSR in the Signing Request Table and
click on the **Actions Menu -> Upload Signed Certificate**.
Select the signed certificate file and select the `usage` field for how this certificate will be used.

.. image:: images/UI/Certificates_Signing_Request_Upload.png
    :align: center

|

------------------
CSR using REST API
------------------
In order to generate a CSR, use the REST API:

* (*Pre*) Generate a Certificate Authority (CA) Root Certificate and Private Key pair which will be used to sign the Certificate.
* Export a Certificate Signing Request: ``POST /api/certs/v1/signing_request``.
  The eShield-Q Gateway generates a Private Key and exports the CSR for the user to sign with the CA.
  To block the private key's export, set ``block_private_key_export`` to ``true``
  (a JSON boolean). ``GET /api/certs/v1/signing_requests`` reports it for each request.
* Sign the CSR with the CA Root Private Key.
* Upload the signed certificate to the eShield-Q Gateway via the ``POST /api/certs/v1/signed_csr`` endpoint, setting the ``usage`` field to how the
  certificate will be used (e.g. ``IPSEC``, ``HTTPS_SERVER``, or ``SYSLOG_CLIENT``).
* Verify the certificate details using the ``GET /api/certs/v1/ipsec/all`` and ``/api/certs/v1/details`` endpoints.


.. _cert_details:

Certificate Information and Details
-----------------------------------
The eShield-Q Gateway provides information and details of all certificates on the system.
Certificate Information enpoints give a summary of the certificate and contains a Unique Identifier called the `fingerprint`
which is used in other Certificate Operations.
Certificate Details endpoints give the full description of the certificate and contains all fields in the certificate.

-------------------------------------
Web Interface Certificate Information
-------------------------------------
The eShield-Q Gateway Web Interface can be used to view details of and manage certificates on the Certificates Page:

.. image:: images/UI/Certificates.png
    :align: center

|

To view the details of a certificate, click on the Actions Menu -> View Details which opens a slideout containing the full details of the certificate.

The **extensions** row lists each extension. Subject Alternative Name, Key Usage,
Extended Key Usage, Basic Constraints and the Subject and Authority Key Identifiers
read as ``openssl x509 -text`` prints them, for example
``subjectAltName(Not Critical): DNS:gw2.example.com, IP Address:192.0.2.2``.
Other extensions, such as Authority Information Access and CRL Distribution Points,
are shown in raw form.
Check the Subject Alternative Name there to confirm the identity a certificate
carries, and compare its key identifiers with ``openssl x509 -noout -text -in <file>``
on your own copy of the certificate. A few values read differently from ``openssl``:

- A directory name is written like the **subject** row, ``DirName:CN=gw2,O=Example``,
  where ``openssl`` writes ``DirName:/O=Example/CN=gw2``.
- An ``othername`` that ``openssl`` does not show as text is shown as ``#`` followed
  by its bytes in hex, where ``openssl`` writes ``<unsupported>`` or cannot print the
  extension at all.
- An object identifier that is not a key usage purpose or one of the ``othername``
  types above is shown as its number, such as ``Registered ID:2.5.4.3``, where
  ``openssl`` may print a name.
- A character that could pass for a separator, start a new line or not show at all is
  escaped with a backslash, for example ``\,`` for a comma inside a name, ``\n`` for a
  line break, ``，`` for a fullwidth comma and ``͏`` for an invisible
  combining character. DNS names, email addresses and URIs must be ASCII,
  so any other character in them is escaped too. A space at either end of a value, or
  next to another space, is shown as ``\x20`` so that it stays visible.

.. image:: images/UI/Certificate_Details.png
    :align: center

|

--------------------------------
REST API Certificate Information
--------------------------------
The REST API can be used to get the summary information of certificates:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/certs/v1/ipsec/all``
     - IPsec certificates
   * - ``GET /api/certs/v1/ipsec/ca``
     - All certificate authorities
   * - ``GET /api/certs/v1/ipsec/user``
     - All end-entity (user) certificates

The REST API can be used to check the details of all certificates:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/certs/v1/ipsec/all``
     - IPsec certificates
   * - ``GET /api/certs/v1/details``
     - Certificate details
   * - ``GET /api/certs/v1/tls/server-cert``
     - The HTTPS server (management TLS) certificate
   * - ``GET /api/certs/v1/tls/server-certs``
     - Every management-TLS certificate, classical and post-quantum
   * - ``GET /api/certs/v1/syslog/ca``
     - The syslog CA certificate
   * - ``GET /api/certs/v1/syslog/client-cert``
     - The syslog client certificate

.. _private_keys:

Private Keys
------------
The eShield-Q Gateway generates and stores private keys locally (for example the
key generated with each CSR). The **PKI & Secrets -> Keys & CSRs** page (Keys section) lists the private
keys held on the device by algorithm and fingerprint. Private key material never
leaves the device and is never exported through the API — only key metadata is
listed.

.. image:: images/UI/Certificate_Keys.png
    :align: center
    :scale: 50%

|

Using the REST API:

* List private keys: ``GET /api/certs/v1/ipsec/private_keys``. Each key's
  ``block_private_key_export`` is ``true`` when its export is blocked.

A key is blocked when its CSR or its upload blocks it. A key stored before the
gateway offered this setting is not blocked. To block an uploaded key, upload
it again with its export blocked; a key made by a CSR cannot be blocked later,
so replace it with a new CSR that blocks its export.

--------------------
Upload a Private Key
--------------------

A private key made off the device is uploaded encrypted, together with its
passphrase. The device accepts one form: an encrypted PKCS#8 PEM file
(``-----BEGIN ENCRYPTED PRIVATE KEY-----``) protected with PBES2, using PBKDF2
with HMAC-SHA-256, HMAC-SHA-384 or HMAC-SHA-512, a salt of at least 16 bytes and
1,000 to 1,000,000 iterations, and AES-256-CBC. Any other form, including an
unencrypted key, is refused with a message that names the accepted form.

Encrypt the key with OpenSSL 3.2 or later. Earlier versions write an 8-byte
salt, which the device refuses.

.. code-block:: bash

    openssl pkcs8 -topk8 -v2 aes-256-cbc -in gw.key -out gw-enc.key

The passphrase is used only to decrypt the key during the upload and is never
stored. The device stores the key itself encrypted.

To keep the key from ever being exported from the eShield-Q Gateway, block its
export when you upload it. Once blocked, it stays blocked: uploading the same
key again without blocking it does not clear it. A key you delete and upload
again is blocked only if that upload blocks it.

Using the REST API:

* Upload a private key: ``POST /api/certs/v1/ipsec/private_key``, a multipart
  form with the encrypted key as ``file`` and its ``passphrase``. To block its
  export, add ``block_private_key_export`` set to ``true``.

.. _cert_revocation_lists:

Certificate Revocation Lists
----------------------------

The eShield-Q Gateway can check a VPN peer's certificate against the Certificate
Revocation List (CRL) or OCSP server named in it, and refuse a certificate its CA
has revoked. It downloads from the servers you list, over the WAN. With no
servers listed it downloads nothing and does not check revocation.

To turn checking on:

1. Find the CRL distribution point and OCSP URLs in your peers' certificates and
   look up each server's IPv4 address. On your workstation,
   ``openssl x509 -in peer.pem -noout -text`` shows them under
   *X509v3 CRL Distribution Points* and *Authority Information Access*. Include
   the certificates of any intermediate CA.
2. On **VPN -> Advanced -> Certificate Revocation**, add each server's address
   and port (80 or 8080), then select **Save**. The badges show whether
   downloads are on and whether the WAN exceptions are in place.
3. In **Firewall -> Rules**, add a WAN output **Permit-Reflect** rule for each
   server: source the gateway's WAN address, destination the server's address,
   protocol TCP, destination port the server's port
   (:ref:`acl_stateful`).

Using the REST API: ``GET`` and ``PUT /api/ipsec/v1/revocation/servers``, with a
body such as ``{"servers": [{"address": "203.0.113.10", "port": 80}]}``. In the
response, ``downloads_enabled`` reports whether checking is on, and
``last_error`` names the step that failed when the list could not be applied.

Saving never drops a VPN session. Things to plan for:

* Only a certificate listed as revoked is refused. When the gateway cannot get
  an answer, it accepts the certificate.
* The gateway connects only to the addresses and ports you list. A server that
  redirects to another host, is served from a content delivery network, or has
  several addresses can only be reached at the addresses listed. A certificate
  whose CRL is published only over LDAP, and that names no OCSP responder,
  cannot be checked.
* Each CRL or OCSP URL the gateway cannot reach adds up to 5 seconds to
  establishing the connection, for every certificate in the chain. List every
  server your certificates name.
* The gateway keeps a downloaded CRL until its *next update* time, so a peer
  revoked after connecting is refused at its first re-authentication after
  that time. Set the re-authentication interval of the connection accordingly.
* While the gateway starts, certificates are not checked until the WAN
  exceptions are restored.


.. _cert_examples:

Example Certificate Operations
------------------------------

This section contains example OpenSSL commands that can be used to generate and sign certificates.

.. _ca_generation:

---------------------------------
Example CA Certificate Generation
---------------------------------

The below OpenSSL commands can be used to generate a self-signed (Root) Certificate Authority
which can be used to sign a Certificate Signing Request (CSR) for use by the eShield-Q Gateway.

The command uses a configuration file. First save the following as ``openssl_root.conf``:

.. code-block:: bash

    ####################################################################
    [ ca ]
    default_ca    = CA_default      # The default ca section

    [ CA_default ]
    dir              = .
    certs            = $dir
    crl_dir          = $dir
    new_certs_dir    = $dir
    database         = $dir/syslog-root-ca-index.txt
    serial           = $dir/syslog-root-ca.srl

    default_days     = 3650         # How long to certify for
    default_crl_days = 30           # How long before next CRL
    default_md       = sha384       # Use public key default MD
    preserve         = no           # Keep passed DN ordering

    x509_extensions  = v3_ca        # The extensions to add to the cert

    email_in_dn     = no            # Don't concat the email in the DN
    copy_extensions = copy          # Required to copy SANs from CSR to cert

    policy            = signing_policy

    ####################################################################
    [ req ]
    default_bits       = 4096
    distinguished_name = ca_distinguished_name
    x509_extensions    = v3_ca
    string_mask        = utf8only

    ####################################################################
    [ ca_distinguished_name ]
    countryName         = Country Name (2 letter code)
    countryName_default = US

    stateOrProvinceName         = State or Province Name (full name)
    stateOrProvinceName_default = California


    organizationName            = Organization Name (eg, company)
    organizationName_default    = Quantum eMotion

    commonName         = Common Name (e.g. server FQDN or YOUR name)
    commonName_default = TEST Root CA 1

    emailAddress         = Email Address
    emailAddress_default = info@quantumemotion.com

    ####################################################################
    [ v3_ca ]

    subjectKeyIdentifier   = hash
    authorityKeyIdentifier = keyid:always, issuer
    basicConstraints       = critical, CA:true
    keyUsage               = keyCertSign, cRLSign

    ####################################################################
    [ v3_intermediate_ca ]

    subjectKeyIdentifier   = hash
    authorityKeyIdentifier = keyid:always, issuer
    basicConstraints = critical, CA:true, pathlen:0
    keyUsage = critical, digitalSignature, keyCertSign, cRLSign
    extendedKeyUsage = serverAuth

    ####################################################################
    [ signing_policy ]
    countryName            = optional
    stateOrProvinceName    = optional
    localityName           = optional
    organizationName       = optional
    organizationalUnitName = optional
    commonName             = supplied
    emailAddress           = optional

    ####################################################################
    [ signing_req ]
    subjectKeyIdentifier   = hash
    authorityKeyIdentifier = keyid,issuer
    basicConstraints       = CA:FALSE
    keyUsage               = digitalSignature, keyEncipherment

Then, in the same folder, generate the CA key and certificate:

.. code-block:: bash

    openssl req -x509 -newkey rsa:4096 -sha384 -days 3650 -keyout root_key.pem -out root_cert.pem -config openssl_root.conf


.. _cert_generation:

------------------------------
Example Certificate Generation
------------------------------

If you have not already generated a CA Certificate, see :ref:`ca_generation`.

The below OpenSSL (v3.0+) commands can be used to generate a Certificate Signing Request (CSR).

Replace each ``<...>`` with your own value. You can also replace the example filenames
``example_key.pem`` and ``example.csr`` with your own filenames.

.. literalinclude:: examples/make_csr.sh
    :language: bash

.. _cert_signing:

---------------------------
Example Certificate Signing
---------------------------

A PEM formatted CSR file is exported from eShield-Q Gateway in most cases.
The below OpenSSL (v3.0+) commands can be used to sign the CSR using the CA Certificate and Private Key.
Run them in the folder that holds ``root_cert.pem`` and ``root_key.pem``.

Replace the example CSR filename ``example.csr`` with your own CSR filename, and ``example_cert.pem``
with a filename for your certificate (for example, the gateway's name). OpenSSL asks for the CA key's
pass phrase.

.. literalinclude:: examples/sign_csr.sh
    :language: bash

The last command must list the DNS names and IP addresses entered in the CSR. If it does not, do not
upload the certificate.
