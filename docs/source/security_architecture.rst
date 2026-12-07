.. _security_architecture:

Security Architecture
=====================

eShield-Q Gateway is built for cloud-native network security. Every layer of
the appliance, from the cloud host up to the individual cryptographic key, is
designed so that a compromise of one layer does not expose all layers. This
chapter explains what protects your traffic, your keys and the appliance
itself, and where in the Web UI you can see each protection at work.

The four pillars of eShield-Q security:

#. :ref:`Quantum entropy <quantum_entropy>` continuously reseeds the system's random pool once the entropy service is configured.

#. :ref:`Post-quantum cryptography <pqc_stack>` protects every connection to and through the gateway, not only the VPN tunnels.

#. The patent-pending :ref:`SecureKey Cryptographic Library <securekey_library>` keeps keys protected while they are in use.

#. :ref:`Confidential Computing <confidential_computing>` keeps the running appliance out of reach of the cloud host, on Azure, AWS and Google Cloud.

.. _quantum_entropy:

Quantum Entropy
---------------

The strength of every key starts with the randomness it is generated from. A
virtual machine has few natural sources of randomness, and the ones it has are
shared with the host. eShield-Q Gateway therefore draws its entropy from
Quantum eMotion's **quantum entropy as a service (QEaaS)**: a hardware quantum
source outside the VM whose output is delivered to the appliance over an
authenticated, encrypted channel and fed into the operating system's entropy
pool.

What this gives you:

* With the entropy service configured and healthy, the operating system's
  random pool that every private key, session key, nonce and one-time password
  is drawn from is continuously reseeded from quantum randomness rather than
  from timing noise the cloud host can observe or influence. The **System ->
  Services** page shows whether that is the case (see :ref:`entropy_service`).
* The cryptographic engine runs in FIPS 140-3 mode and additionally maintains
  its own in-boundary seed source, so key generation never depends on a single
  entropy path.
* The credential the appliance uses to reach the entropy service is uploaded by
  an administrator and stored encrypted; it is never shown by the API or the UI.

.. _entropy_service:

Entropy Service Status
~~~~~~~~~~~~~~~~~~~~~~

The gateway is a *consumer* of QEaaS: it draws entropy from the service, but
cannot supply entropy to other systems. The **System -> Services** page (Entropy
Service section) shows the health of that connection and whether the QEaaS
credential the gateway authenticates with is in place.

.. image:: images/UI/Entropy_Service.png
    :align: center
    :scale: 50%

|

The status reports the **service state**, the time and size of the **Last
retrieval** from QEaaS, and the **Last feed** of validated quantum entropy to
the kernel. The client buffers each retrieval and feeds that buffer as needed;
retrievals can therefore be several minutes apart during healthy operation.

* ``healthy`` requires a recent retrieval or validated feed and no pending source
  failure. A buffered feed does not clear a retrieval failure, and a new retrieval
  does not clear a validation failure until validated entropy reaches the kernel.

* ``degraded`` if an earlier service history is unavailable, until both
  retrieval and a validated feed are observed, even without a recorded error.

* ``failure`` status also reports unresolved failures and a sanitized error category
  in the authentication, network, TLS, or server.

* ``Not recorded`` for older versions without a reporting feed.

Using the REST API:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/eaas/v1/eaas_status``
     - Get the entropy-service status
   * - ``GET /api/eaas/v1/eaas_secrets``
     - List the configured QEaaS credential
   * - ``POST /api/eaas/v1/eaas_secrets``
     - Replace the QEaaS credential
   * - ``POST /api/eaas/v1/eaas_control``
     - Start, stop or restart the entropy client

.. note::
   The QEaaS credential is write-only: it is uploaded by an administrator, can be
   replaced or deleted, and is never returned by the API or the UI. If the
   service reports ``failed`` or ``degraded``, check the ``eaas`` log
   (``GET /api/sys/v1/logs/eaas``).

.. _pqc_stack:

Post-Quantum Cryptography Across the System
-------------------------------------------

Traffic recorded today can be decrypted later by a quantum computer (harvest now,
decrypt later) unless the key exchange that protected it was quantum-safe.
eShield-Q Gateway offers post-quantum key exchange on every connection it terminates;
a peer that supports it is protected automatically, and a peer that does not
falls back to the classical algorithm, which you can see per connection on the
Active Sessions page:

.. list-table::
   :header-rows: 1
   :widths: 28 36 36

   * - Connection
     - Classical key exchange
     - Post-quantum key exchange
   * - IPsec VPN (IKEv2)
     - ECP-384 (CNSA v1.0 default)
     - ML-KEM-768 (pre-selected in the Web UI) or ML-KEM-1024 (RFC 9370,
       RFC 9242), plus optional post-quantum pre-shared keys (PPK, RFC 8784)
   * - Management HTTPS (Web UI, REST API)
     - P-384, P-521
     - Hybrid P-384 + ML-KEM-1024, offered first to every browser and client
   * - Management SSH (CLI)
     - ECDH P-384, P-521; DH group 16/18
     - Hybrid X25519 + ML-KEM-768, offered first to every SSH client

A browser or client that does not yet support ML-KEM still connects using the
classical algorithm; one that does is protected automatically, with nothing to
configure. On the VPN, a connection created in the Web UI carries ML-KEM-768 by
default; choose ML-KEM-1024 or add a PPK per connection as described in
:ref:`post_quantum_safe_mlkem`.

Site-to-site IKEv2 peers can also authenticate each other with **ML-DSA**
certificate signatures. Each configured direction requires the selected
parameter set, so a peer that cannot use it fails authentication. The IKE
proposal separately controls key exchange. See :ref:`site_to_site_mldsa`.

The algorithm policy follows the **US National Security Agency's Commercial
National Security Algorithm** suites: `CNSA v1.0
<https://media.defense.gov/2021/Sep/27/2002862527/-1/-1/0/CNSS%20WORKSHEET.PDF>`_
defaults for IKE and IPsec, the `CNSA v2.0
<https://media.defense.gov/2022/Sep/07/2003071836/-1/-1/0/CSI_CNSA_2.0_FAQ_.PDF>`_
ML-KEM-1024 selection, and an optional CNSA-only enforcement mode that
refuses weaker per-connection choices. Pre-shared-key peer authentication is
not offered at all, and certificate keys other than RSA 3072 or 4096 bits
or ECC P-384 or P-521 are rejected.

.. _securekey_library:

SecureKey Cryptographic Library
-------------------------------

Encrypting traffic is only as safe as the key doing the encrypting. In a
conventional gateway that key sits unprotected in process memory for the life
of the connection, and in a cloud VM that memory is the attack surface: a
zero-day in any co-located service, a memory-disclosure bug, a side channel or a
host with more access than it should have can read the key and, with it, the
traffic. The patent-pending **SecureKey Cryptographic Library** from Quantum
eMotion is built to remove that exposure. What it protects you from:

* **Key disclosure attacks** --- Keys are protected in memory for their whole
  lifetime, so a memory dump, a leaked core file or a read of process memory
  yields no usable key.
* **Zero-day exploits in the software around the keys** --- Cryptographic
  operations run inside dedicated crypto workers behind hardware memory
  protection, so a vulnerability exploited elsewhere in the same process does
  not reach the keys.
* **Side-channel attacks** --- Key handling is designed so that timing and memory
  access patterns do not reveal key material to a neighboring tenant or a
  compromised host.
* **Memory attacks in the cloud** --- Together with :ref:`Confidential Computing
  <confidential_computing>`, keys are shielded both from software running
  inside the VM and from the cloud infrastructure underneath it.
* **Tampered cryptography** --- The library checks its own integrity at runtime
  and refuses to operate if it has been modified, and it runs in **FIPS 140-3**
  mode so only approved algorithms are used.

SecureKey is the cryptographic engine behind every network-facing service on
the appliance: the IPsec data plane, IKE negotiation, HTTPS termination for the
Web UI and REST API, SSH, and the entropy daemon all run their AES, RSA, ECDSA,
ML-KEM and ML-DSA operations through it. Keys generated by the management
application itself are created in FIPS mode and stored encrypted on the sealed
volume (see :ref:`vtpm_support`).
More about the library is available at https://www.quantumemotion.com/#eShield-Q.

.. _confidential_computing:

Confidential Computing
----------------------

A cloud VM normally trusts its host, so a cloud hypervisor can read the guest's memory,
and with it every key and every packet in flight. eShield-Q Gateway is
validated as a **Confidential VM on AMD SEV-SNP hardware in Azure, AWS and
Google Cloud**, so the running appliance is encrypted with a key the cloud
provider does not hold and its integrity is attested by the CPU.

What is protected:

* **Memory** --- Encrypted with a per-VM key held in the processor. The
  hypervisor, other tenants and the cloud operator cannot read the gateway's
  keys, configuration or traffic from memory.
* **Integrity** --- Enforced by SEV-SNP: the host cannot replay, remap or inject
  into guest memory without detection.
* **Identity** --- :ref:`Enrollment <device_enrollment>` of the appliance
  presents the cloud platform's signed instance identity document (this is the
  cloud's attestation of the instance, separate from the SEV-SNP memory
  measurement), so the licensing service issues credentials only to a genuine eShield-Q
  Gateway instance.

Confidential Computing complements, and does not replace, the protections
inside the guest:

* **Signed and measured code** --- Every executable and library on the root
  filesystem is signed and measured before it runs; anything modified is refused
  and the refusal is recorded in the audit log. The boot chain is signed for
  Secure Boot; whether each cloud's listing runs with it is in
  :ref:`cloud_platform_security`.
* **Encrypted persistent storage** --- Configuration, secrets and logs live on an
  encrypted volume whose key is sealed to the :ref:`VM's virtual TPM <vtpm_support>`,
  so the volume cannot be opened on another host.
* **Mandatory access control** --- Every service is confined to exactly the files,
  sockets and devices it needs. A compromised service cannot reach another service's
  keys or configuration.
* **Kernel lockdown** --- The running kernel refuses modification, so a
  compromise of any user-space component cannot escalate into the kernel.
* **Per-service sandboxes** — Each service runs with its own restricted system
  call filter, private namespaces and resource limits.

Deployment guidance for each cloud, including the confidential VM sizes to
choose, is in :ref:`confidential_vm`. Intel TDX is not supported in this
release.

.. _cloud_platform_security:

Cloud Platform Settings and Shared Responsibility
-------------------------------------------------

Some of the gateway's protection depends on how the VM is deployed, and on who
else can reach it through your cloud account.

* **Always enable the vTPM** on every cloud. The gateway seals the key of its
  encrypted volume to it. Without a vTPM the gateway still starts, but that key is
  kept on the VM's own disk, so anyone who can read the disk can read the
  volume.
* **Enable Secure Boot** on Azure and Google Cloud. The image carries its own
  UEFI keys, so the firmware verifies the gateway's boot chain. On AWS the AMI
  enables it and there is nothing to set at launch. The per-cloud settings are in
  :ref:`azure_platform_security`, :ref:`aws_platform_security` and
  :ref:`google_platform_security`.

**Your cloud account is part of the appliance's security boundary.** Any cloud
identity that can write the gateway's OS disk, or replace it from a snapshot, can
tamper with the appliance. Without a
vTPM, an identity that can only read the disk or a snapshot can also read the
gateway's encrypted volume. The serial console shows the boot output and the
command-line sign-in, which requires a gateway user account once the gateway is
set up, with what each account can do set by its role; before the first
administrator exists, anyone at the console who knows the instance ID can create
one (see :ref:`initial_user`).
Restrict disk, snapshot and serial-console rights in your cloud account to the
people who administer the gateway.

.. _layered_defence:

Detection and Audit
-------------------

Prevention is layered with detection. Violations of any of the controls above
are recorded in the appliance audit log, together with every administrative
action, login, enrollment and update:

* Integrity measurement violations (a modified or unsigned file was refused).
* Mandatory access control violations (a service attempted an access outside its
  confinement).
* Kernel lockdown violations.
* Firewall (ACL) denials, reported per rule on the **Monitoring** pages.
* Authentication events: logins, failed attempts, lockouts, MFA enrollment,
  role changes.

The audit log is available on the Web UI via the **Monitoring -> Logs** page and
through ``GET /api/sys/v1/logs/audit``, and can be forwarded over authenticated,
encrypted :ref:`syslog <syslog_configuration>`. The security-oriented
:ref:`system report <system_report>` summarizes the current security settings
and open ports when you need evidence for a review.
