Certificates
============

.. _certificates:

Certificate Support
-------------------
The eShield-Q Gateway supports Certificate Based Authentication.

The eShield-Q Gateway enforces key-strength compliance for internally
generated and user uploaded certificates:

* RSA keys: 3072-bit or larger
* EC keys: P-384 or P-521
* ML-DSA keys: ML-DSA-44, ML-DSA-65 or ML-DSA-87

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
certificates for the management web interface.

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
     - No
     - The IPsec daemon has no ML-DSA support, so such a credential could never
       establish a tunnel. The request is refused with an explanation rather
       than accepted and failed later. This applies to the certificate the
       tunnel authenticates with -- not to the remote-access EAP server
       certificate below.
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

A certificate is refused for these usages if **either** its own key is ML-DSA
**or** it was signed by an ML-DSA issuer: the gateway must be able to verify the
whole chain, not only read the key.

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

* POST ``/api/certs/v1/user``
* POST ``/api/certs/v1/tls/client-cert``
* POST ``/api/certs/v1/syslog/ca``


.. _cert_csr:

Certificate Signing Request (CSR)
---------------------------------

The eShield-Q Gateway supports Certificate Signing Requests (CSR) which can be used to generate 
private keys local to the eShield-Q Gateway and export a CSR. The CSR can then be signed by a Certificate Authority (CA)
to generate a signed Certificate. This signed Certificate can be uploaded to the eShield-Q Gateway and used 
to authenticate the eShield-Q Gateway.

This process is used in multiple scenarios including generating IPsec identity certificates,
Syslog client certificates, and HTTPS certificates for Web authentication. 

The key algorithm is chosen when the request is created: **RSA**, **ECDSA** or
**ML-DSA**. ML-DSA requests take a parameter set instead of a key size or curve,
and no signature hash -- see :ref:`mldsa_certs` for where each may be used.


-----------------------
CSR using Web Interface
-----------------------
The eShield-Q Gateway Web Interface **PKI & Secrets -> Keys & CSRs** page (Signing Requests section) can be used to create CSRs and upload signed certificates:

.. image:: images/UI/Certificates_Signing_Request.png
    :align: center

|

The CSR PEM formatted data is displayed in the Signing Request Table and can be downloaded then signed by a Certificate Authority.
To Upload the signed certificate to the eShield-Q Gateway, find the CSR in the Signing Request Table and 
click on the Actions Menu -> Upload Signed Certificate.
Select the signed certificate file and select the `usage` field for how this certificate will be used.

.. image:: images/UI/Certificates_Signing_Request_Upload.png
    :align: center

|

------------------
CSR using REST API
------------------
In order to generate a CSR, use the REST API:

* (*Pre*) Generate a Certificate Authority (CA) Root Certificate and Private Key pair which will be used to sign the Certificate.
* Export a Certificate Signing Request: POST ``/api/certs/v1/signing_request``.
  The eShield-Q Gateway generates a Private Key and exports the CSR for the user to sign with the CA.
* Sign the CSR with the CA Root Private Key.
* Upload the signed certificate to the eShield-Q Gateway via the POST ``/api/certs/v1/signed_csr`` endpoint, setting the ``usage`` field to how the
  certificate will be used (e.g. ``IPSEC``, ``HTTPS_SERVER``, or ``SYSLOG_CLIENT``).
* Verify the certificate details using the GET ``/api/certs/v1/all`` and ``/api/certs/v1/details`` endpoints.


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

.. image:: images/UI/Certificate_Details.png
    :align: center

|

--------------------------------
REST API Certificate Information
--------------------------------
The REST API can be used to get the summary information of certificates:

* GET ``/api/certs/v1/all``
* GET ``/api/certs/v1/ca``
* GET ``/api/certs/v1/user``

The REST API can be used to check the details of all certificates:

* GET ``/api/certs/v1/all``
* GET ``/api/certs/v1/details``
* GET ``/api/certs/v1/tls/server-cert``
* GET ``/api/certs/v1/tls/server-certs`` (every management-TLS certificate,
  classical and post-quantum)
* GET ``/api/certs/v1/syslog/ca``
* GET ``/api/certs/v1/syslog/client-cert``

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

* List private keys: GET ``/api/certs/v1/private_keys``

.. _cert_revocation_lists:

Certificate Revocation Lists
----------------------------

The eShield-Q Gateway does not support Certificate Revocation List (CRL) used to revoke certificates.
This feature will be added in a future update.

Currently the eShield-Q Gateway allows management of Certificates via the REST API, including deletion of Certificates.
IPsec Connections may be configured for re-authentication which does not require CRLs, but does enforce Certificate Date validation.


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

.. code-block:: bash

    openssl req -x509 -newkey rsa:4096 -sha384 -days 3650 -keyout root_key.pem -out root_cert.pem -config openssl_root.conf

OpenSSL Configuration file (openssl_root.conf)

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


.. _cert_generation:

------------------------------
Example Certificate Generation
------------------------------

The below OpenSSL (v3.0+) commands can be used to generate a Certificate Signing Request (CSR).

.. code-block:: bash

    # below adds subjectAltName to the CSR
    openssl req -new -nodes -sha384 \
    -subj "/CN=Test Certificate/O=Organization/ST=CA/C=US" \
    -extensions v3_req \
    -reqexts SAN \
    -key test_key.pem \
    -out test.csr \
    -config <(cat /etc/ssl/openssl.cnf <(printf "[SAN]\nsubjectAltName=DNS:10.10.10.1"))

.. _cert_signing:

---------------------------
Example Certificate Signing
---------------------------

A PEM formatted CSR file is exported from eShield-Q Gateway in most cases.
The below OpenSSL (v3.0+) commands can be used to sign the CSR using the CA Certificate and Private Key.

.. code-block:: bash

    # Sign the CSR using the CA certificate and Private Key
    openssl x509 -req -days 3650 -in test.csr \
    -CA root_cert.pem -CAkey root_key.pem \
    -CAcreateserial \
    -out test_cert.pem \
    -extfile <(cat /etc/ssl/openssl.cnf <(printf "[SAN]\nsubjectAltName=DNS:10.10.10.1")) \
    -extensions SAN