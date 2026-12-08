.. _security_configuration:

Security Configuration
======================

The eShield-Q Gateway supports optional security features that are recommended for production networks.

.. _confidential_vm:

Confidential Computing (AMD SEV-SNP)
------------------------------------
eShield-Q Gateway is validated as a Confidential VM on AMD SEV-SNP hardware in
Azure, AWS and Google Cloud. A Confidential VM encrypts the whole of the
gateway's memory with a key held in the processor, so the cloud host, other
tenants and the cloud operator cannot read the keys, configuration or traffic of
the running appliance, and SEV-SNP integrity protection stops the host from
tampering with guest memory. The platform's attestation is used at enrollment to
prove the instance is a genuine eShield-Q Gateway before credentials are issued.
What this protects, and how it fits with the appliance's other defenses, is
explained in :ref:`confidential_computing`.

Deploy as a Confidential VM whenever the region offers one. Confidential VM sizes
carry a performance cost relative to the same size without memory encryption;
size the VM with headroom for it (see :ref:`performance_features`).

Confidential VM families, with the per-cloud steps in each deployment chapter:

* :ref:`azure_confidential`: DCasv5 / DCadsv5 and ECasv5 / ECadsv5 confidential sizes, for example
  ``Standard_EC8ads_v5``.
* :ref:`aws_confidential`: c6a, m6a and r6a with **AMD SEV-SNP** enabled at launch, for example
  ``c6a.2xlarge``.
* :ref:`google_confidential`: n2d and c3d with **AMD SEV-SNP** selected as the Confidential VM
  type, for example ``n2d-standard-8``.

Intel TDX is not supported in this release.

.. _vtpm_support:

vTPM Support
------------
eShield-Q Gateway stores its configuration, secrets and logs on an encrypted
volume whose key is sealed to the virtual TPM (vTPM) of the VM in AWS, Azure
and Google Cloud. The volume can only be opened on the same instance, so a copied
disk yields nothing. Always deploy with the vTPM enabled: without it the key is
kept on the VM's own disk (see :ref:`cloud_platform_security`).
The :ref:`Device Identity <device_identity>` key is generated on the appliance and kept on that
encrypted volume.

Confidential VM sizes include a vTPM. To launch any other VM with a vTPM follow
the instructions below or use the eShield-Q Gateway Terraform modules:

* `Azure <https://learn.microsoft.com/en-us/azure/virtual-machines/trusted-launch>`_
* `AWS <https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/nitrotpm.html>`_
* `Google <https://cloud.google.com/compute/shielded-vm/docs/modifying-shielded-vm>`_

.. _security_policy:

Security Policy Settings
------------------------
System-wide authentication policy is configured on the Web UI **System -> Security**
page (Security Settings section, or the REST API). The policy controls:

* **OTP Enforcement** -- when enabled, every user must present a one-time
  password (MFA) at login, regardless of their individual OTP setting. It
  cannot be enabled while an active administrator has not enrolled a factor.
  A user who has not enrolled can still sign in, but the session reaches
  nothing except enrollment until they finish it.
* **Administrator-mediated enrollment** (``otp_enrollment_requires_admin_token``,
  on by default) -- a user enrolling from one of those enrollment-only sessions
  must also present a single-use code issued by an administrator, so a stolen
  password on its own cannot register an attacker's authenticator.
* **Auth token timeout** -- the longest an issued API/UI session token remains
  valid (default 30 minutes; accepted range 60 to 86400 seconds). A logout, a
  password change or a role change signs the session out sooner; this is the
  cap when none of those happen, so keep it short on a shared or remotely
  reachable appliance.
* **Password lifetime** (``password_timeout_sec``) -- how long a password
  remains valid before it must be changed: 1 to 365 days (86400 to 31536000
  seconds), or **Passwords never expire** (``0``). The default is 90 days. Any
  other value is refused with ``422`` and the policy is left unchanged. A user
  whose password has expired is asked to change it at the next login; the new
  password starts a full lifetime.

  NIST SP 800-63B and the CIS password guidance no longer recommend periodic
  expiry for accounts protected by a second factor. If your policy follows
  them, enforce OTP and choose **Passwords never expire**; keep a lifetime
  where your compliance regime still requires rotation.
* **Login lockout** -- how many failed logins one client address may make
  against one account before the appliance stops checking the credential and
  answers ``429 Too Many Requests`` with a ``Retry-After`` header. Three
  settings: the **threshold** (default 5 failures, ``0`` disables the limiter),
  the **counting window** the failures must fall inside (default 900 s), and the
  **lockout duration** (default 300 s). Wrong passwords and wrong one-time
  passwords both count, on the login and change-password endpoints alike.

  A lockout applies to one **client address and account pair**, so an
  administrator locked out from one network can still log in from another, and
  nobody can lock a named administrator out from everywhere by guessing at the
  name. Attempts made while locked out are refused without being counted, so
  continued guessing cannot extend a lockout: it always ends the configured
  duration after the last real failed attempt. Set the threshold lower than any
  lockout policy on an upstream directory, or a spray locks the directory
  account before this limiter trips.

.. image:: images/UI/System_Security.png
    :align: center
    :scale: 50%

|

Using the REST API:

* Get the security policy: ``GET /api/auth/v1/settings``
* Set the security policy: ``POST /api/auth/v1/settings`` (``otp_enforce``,
  ``token_timeout_sec``, ``password_timeout_sec``,
  ``login_lockout_threshold``, ``login_lockout_window_sec``,
  ``login_lockout_duration_sec``)

.. note::
   ``POST /api/auth/v1/settings`` replaces the whole policy. Send every field,
   including the lockout settings, or the omitted ones revert to their
   defaults.

.. _audit_log:

Audit Log
---------
eShield-Q Gateway supports comprehensive logging for audit purposes.

The audit log is accessible using the Web UI Monitoring -> Logs
and using the REST API ``/api/sys/v1/logs/<log_name>`` endpoints.

The audit log records every administrative action, login and enrollment event,
and every violation of the appliance's own defenses: a modified or unsigned
file refused at load, a service reaching outside its confinement, an attempt to
modify the running kernel. Firewall (ACL) denials are reported per rule on the
**Monitoring** pages. The layers behind those records are described in
:ref:`layered_defence`.




.. _tls_config:

Enable Certificate Based Authentication (Mutual TLS)
----------------------------------------------------
eShield-Q Gateway supports Certificate Based Authentication (Mutual TLS) to enhance the security of the HTTPS REST API.
When enabled for the system, the REST API will require client certificates in addition to the Password, and (optionally) a OTP for login.

The SSH user login is always Certificate based, while client side certificates for
HTTPS REST API is optional - though recommended.

Every HTTPS connection to the management interface already negotiates hybrid
post-quantum key exchange (P-384 + ML-KEM-1024) with browsers and clients that
support it, and P-384 with those that do not; nothing needs to be configured
(see :ref:`pqc_stack`). Mutual TLS adds *client* authentication on top.

Mutual TLS is configured on the Web UI **System -> Security** page (TLS section, or the
REST API). The available settings are ``ssl_verify_client`` (enable/disable
client-certificate verification) and ``ssl_verify_depth`` (the maximum
certificate chain depth accepted):

.. image:: images/UI/System_TLS.png
    :align: center
    :scale: 50%

|

To Enable Client Certificate Authentication (Mutual TLS) for HTTPS:

#. :ref:`Generating new client private keys and certificates <cert_generation>`.
#. Login as an administrator.
#. Upload a client certificate via the ``POST /api/certs/v1/tls/client-cert`` endpoint
#. Verify the certificate is in the list using the ``GET /api/certs/v1/tls/client-cert`` endpoint
#. Enable Mutual TLS for the system using ``POST /api/sys/v1/tls_settings`` with the ``ssl_verify_client`` field set to ``on``

Now the client certificate is trusted by the system and must be provided in order to access the REST API.

While Mutual TLS is enabled, at least one client CA must stay trusted: the
gateway refuses to delete the last one. Upload its replacement first, or
disable Mutual TLS, then delete it. Enabling Mutual TLS likewise needs at least
one uploaded client CA.
If the client certificate is not provided, the eShield-Q Gateway will respond with a 400 error as shown below.

.. image:: images/mutual_tls_error.png
    :align: center

If using the python REST Client library, you can use the ``cert`` parameter to provide the Client Private Key and Certificate files for Authentication.

.. code-block:: python

    requests_kwargs["cert"] = (client_cert_file, client_key_file)
    requests.post(url, **requests_kwargs)

.. _https_certificates:

Custom HTTPS Certificates
-------------------------

By default, the eShield-Q Gateway uses a (self-signed) Certificate for HTTPS Authentication.
Most Browsers will require adding a security exception to allow using self-signed certificates,
and in general it is not recommended to use self-signed certificates in production networks.

The eShield-Q Gateway allows custom certificates to be used for HTTPS authentication.
As part of a secure network an eShield-Q Gateway administrator may use a Certificate Authority (CA) to sign the eShield-Q Gateway HTTPS certificate.
The CA Root Certificate can be used by client and browsers so that the eShield-Q Gateway can be authenticated.

In order to use a custom signed HTTPS certificate, use the REST API:

* Generate a Certificate Authority Root Certificate and Private Key pair which will be used to sign the HTTPs Certificate
* Export a Certificate Signing Request: ``POST /api/certs/v1/signing_request`` see :ref:`cert_csr`

  * Set the `ip_addrs` field to include the Management Interface IP Address.
  * Set the `dns_names` field to include the Management Interface DNS Name.
  * Note the eShield-Q Gateway generates a Private Key and exports the CSR for you to sign.

* Sign the CSR with the CA Root Private Key
* Upload the signed certificate to the eShield-Q Gateway via the ``POST /api/certs/v1/signed_csr`` endpoint with the `usage` field set to https_server
* Upon success the new HTTPS certificates will be used by the eShield-Q Gateway.
* Verify the HTTPS Server Certificate details using the ``GET /api/certs/v1/tls/server-cert`` endpoint


.. _syslog_configuration:

Syslog Configuration
--------------------
The eShield-Q Gateway uses industry standard Syslog formats for system event logging.
A remote Syslog Server can be used to receive these events.

Alternatively the System logs may be retrieved using the Web UI Monitoring -> Logs
and using the REST API ``/api/sys/v1/logs/<log_name>`` endpoints.

The Syslog server may be on a LAN or WAN network and must accessible to the eShield-Q Gateway over the Management Interface.

------------------------
Web UI Syslog Management
------------------------

The Web UI can be used to manage Syslog settings.

.. image:: images/UI/System_Admin_Syslog.png
    :align: center
    :scale: 50%

|

**Syslog Server Address** is needed only when **Enable Remote Syslog** is ticked.
To stop forwarding and clear the settings, open **System -> Services -> Edit Syslog
Settings**, click **Reset to defaults**, then **Save**.

Remote Syslog setup is achieved via the REST API with ``POST /api/sys/v1/syslog/settings``.

* `server_address` field must be set to the IP address of the remote Syslog Server.
* `server_port` field must be set to the port of the remote Syslog Server.
* `enable_remote_syslog` field must be set to True to enable remote Syslog.
* (Optional *Recommended*) `enable_authentication` field is set to True to enable Syslog Authentication (see below).

------------------------------------
Syslog Authentication and Encryption
------------------------------------

Syslog Authentication and encryption over TLS is supported.

The eShield-Q Gateway allows certificates to be created and uploaded for Syslog authentication via the CSR mechanism.
An eShield-Q Gateway administrator may use a Certificate Authority (CA) to sign the eShield-Q Gateway Syslog certificate and
must provide the CA certificate to the eShield-Q Gateway to allow mutual authentication.

The CA Root Certificate is uploaded via the REST API ``/api/certs/v1/syslog/ca`` endpoint and
allows the eShield-Q Gateway to authenticate the Syslog Server.

In order to generate a Syslog client certificate, use the REST API:

* (*Pre*) Generate a Certificate Authority Root Certificate and Private Key pair which will be used to sign the Certificate
* Export a Certificate Signing Request: ``POST /api/certs/v1/signing_request``  see :ref:`cert_csr`
* Sign the CSR with the CA Root Private Key
* Upload the signed certificate to the eShield-Q Gateway via the ``POST /api/certs/v1/signed_csr`` endpoint with the `usage` field set to `SYSLOG_CLIENT`
* Verify the Certificate details using the ``GET /api/certs/v1/syslog/client-cert`` and ``/api/certs/v1/syslog/ca``
* Enable syslog authentication: ``POST /api/sys/v1/syslog/settings`` with the `enable_authentication` field set to True

.. _syslog_forwarding_troubleshooting:

Verify forwarding is active
~~~~~~~~~~~~~~~~~~~~~~~~~~~

Enabling authentication makes the eShield-Q Gateway **verify the Syslog server's
certificate** before it will send anything. If that certificate does not chain to
the CA Root Certificate you uploaded, the TLS handshake is refused and **no events
are forwarded** -- while ``/api/sys/v1/syslog/settings`` still reads back exactly
the settings you configured, because they are the settings you configured. The
refusal is deliberate: an unauthenticated collector is not one the gateway will
send an audit trail to.

After enabling authentication, confirm delivery at the collector, and if nothing
arrives read the log forwarding log:

* Get the log forwarding log: ``GET /api/sys/v1/logs/syslog-forward``
* Web UI: Monitoring -> Logs -> **Log Forwarding Log**

A certificate mismatch appears there as::

    ... err 19:self-signed certificate in certificate chain - peer '<server>'
    ... error:0A000086:SSL routines::certificate verify failed

The fix is to upload the CA that signed the Syslog server's certificate, not to
disable authentication. Other entries in this log identify the ordinary causes:
``cannot connect to <server>:<port> ... Connection refused`` (the collector is not
listening, or an ACL is in the way) and certificate expiry.


.. _dns_config:

DNS Configuration
-----------------
The eShield-Q Gateway supports DNS configuration allowing for DNS based authentication (DNSSEC) and custom servers.

A list of servers and fallback_servers is configurable.
Users specify a list of IP address, port and domains for DNS servers.

The default DNS servers are Cloudflare and Google, over IPv4 and IPv6:

* 1.1.1.1, 1.0.0.1, 2606:4700:4700::1111, 2606:4700:4700::1001
* 8.8.8.8, 8.8.4.4, 2001:4860:4860::8888, 2001:4860:4860::8844

The same list is used as the fallback set until you change it.

Order matters: the resolver tries the servers in the order listed, so the
first server is the one it uses first. If a server stops answering, the resolver
moves on to the next one in the list and keeps using it; it does not go back to
the first server when that server recovers. List only servers that give the same
answers. The fallback servers are used only when no other DNS server is known.

A new server is added to the end of its list. To change the order:

#. Go to System -> Services and select **Edit DNS Settings**.
#. In the row of the server to move, open the **Actions** menu and select
   **Move up** or **Move down**. Repeat until the list is in the order you want.
#. Select **Save DNS Settings**.

The Web UI can be used to manage DNS settings.

.. image:: images/UI/System_Admin_DNS.png
    :align: center
    :scale: 50%

|

**DNSSEC** can be enabled from the DNS settings (the ``dnssec`` field). When
enabled, the resolver validates DNSSEC signatures on DNS responses.

The REST API can be used to configure DNS:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/sys/v1/dns/settings``
     - Get DNS settings
   * - ``POST /api/sys/v1/dns/settings``
     - Set DNS settings (``servers``, ``fallback_servers``, ``dnssec``)
   * - ``GET /api/sys/v1/dns/status``
     - Get resolver status





Once Security is configured, the eShield-Q Gateway can be used to :ref:`setup IPSec <ipsec_setup>` connections.



