.. _overview:

.. |SecureKey (TM)| unicode:: SecureKey U+2122
   .. with trademark sign



Overview
========

The eShield-Q Gateway is an IPsec VPN and Firewall built for cloud-native
network security. It connects your sites and your remote users over encryption,
reseeds its randomness from quantum entropy, protects every connection with post-quantum
cryptography, keeps keys safe at runtime with the patent-pending
|SecureKey (TM)| Cryptographic Library, and runs on Confidential Computing in
Azure, AWS and Google Cloud. The result is a gateway that protects multi-cloud
and hybrid networks against today's attackers and against the ones who are
recording traffic for tomorrow's quantum computers.

.. _conops:

Concept of Operations
---------------------

The eShield-Q Gateway sits at the edge of a secure cloud network. As an IPsec
VPN it connects private networks to each other across the internet and admits
individual remote users from laptops and phones, from the same gateway. As a
stateful and stateless firewall it filters the traffic entering and leaving
those networks. Everything that crosses it is encrypted with the strongest
commercially available IPsec standards, with post-quantum key exchange on by
default.

The eShield-Q Gateway protects multi-cloud networks and can be used as a cloud
gateway for hybrid networks. The image below shows an example network protected
by the eShield-Q Gateway. The gateway virtual machine is both the security
boundary and the traffic aggregator, allowing multiple private network segments
and remote users to connect securely.

.. image:: images/gateway-overview.png
    :align: center

Each cloud provider has its own concept of virtual networks. eShield-Q Gateway
is designed to operate across all of them; the networking details for each are in
the following chapters:

* :ref:`Azure Cloud <azure_overview>`
* :ref:`Google Cloud <google_overview>`
* :ref:`AWS Cloud <aws_overview>`

Two terms recur throughout this guide. The **management interface** is the
network interface and set of services (Web UI, REST API, SSH) you use to
administer the gateway. The **data plane** is the traffic-forwarding engine that
carries VPN and firewall traffic between the WAN and LAN interfaces; it is
separate from the management interface and governed by its own firewall rules.

.. _security:

Security
--------

The eShield-Q Gateway was designed with security at the forefront. What that
means for you, with the standard or mechanism behind each point:

* **Traffic that stays private, now and after quantum computers** — CNSA v1.0
  algorithm defaults, with ML-KEM post-quantum key exchange on by default for
  IPsec VPN connections and applied automatically to management HTTPS and SSH
  (see :ref:`pqc_stack`).
* **An attacker cannot lift keys from memory** — The patent-pending
  :ref:`SecureKey™ Cryptographic Library <securekey_library>` keeps every key protected in memory
  and guarded by hardware memory protection, for the VPN, the management
  services and the entropy daemon alike.
* **Randomness you can trust** — :ref:`Quantum Entropy <quantum_entropy>` from Quantum eMotion's QEaaS
  service continuously reseeds the gateway's random pool once configured.
* **A host the cloud provider cannot read** — :ref:`Confidential Computing <confidential_computing>` (AMD SEV-SNP)
  on Azure, AWS and Google Cloud, with the instance's cloud identity verified at
  enrollment.
* **Runs only its own signed code** — A measured and signed root filesystem,
  mandatory access control and per-service sandboxes, with every violation
  recorded in the :ref:`audit log <layered_defence>`, and a boot chain signed for
  Secure Boot (per-cloud support in :ref:`cloud_platform_security`).
* **Signed and encrypted updates** — Only an enrolled, licensed gateway can
  obtain a :ref:`Software Update <updates>`, and it installs only after its signature is verified.

The eShield-Q Gateway supports the following security standards.

VPN and firewall:

* `CNSA v1.0 <https://media.defense.gov/2021/Sep/27/2002862527/-1/-1/0/CNSS%20WORKSHEET.PDF>`_ algorithm defaults for IKE and IPsec
* `CNSA v2.0 <https://media.defense.gov/2022/Sep/07/2003071836/-1/-1/0/CSI_CNSA_2.0_FAQ_.PDF>`_ ML-KEM for IKEv2 (RFC 9370, RFC 9242), see
* Post-quantum pre-shared keys (PPK, RFC 8784) for IKEv2
* Certificate keys: RSA (3072 or 4096 bits) and ECC (P-384 or P-521) enforced
* Certificate and EAP based authentication (IKEv2)
* Configurable per-connection algorithms (AES-GCM/CBC, SHA-2, ECP/MODP/Curve25519 groups) with an optional CNSA-only enforcement mode
* *Disallowed*: pre-shared keys (PSK) and IKEv1

Management interface:

* HTTPS using TLS 1.2+ with hybrid post-quantum key exchange (P-384 + ML-KEM-1024)
* Password based authentication + multi-factor authentication (MFA)
* Client certificate authentication (mutual TLS)
* Role based access control (RBAC)
* OpenAPI 3.0 compatible REST API
* Secure Shell (SSH) certificate-based authentication with hybrid post-quantum key exchange (X25519 + ML-KEM-768)
* Command line interface (CLI) accessible over SSH and serial console
* Authenticated + encrypted syslog over TLS
* Encrypted + authenticated software update from Quantum eMotion's secure servers

Platform:

* Confidential VM (AMD SEV-SNP) on Azure, AWS and Google Cloud
* Virtual TPM sealed encryption of configuration, secrets and logs
* Signed, integrity-measured root filesystem; boot chain signed for Secure Boot
* Mandatory access control and kernel lockdown, with violations in the audit log
* Quantum entropy source (QEaaS) reseeding the system's random pool

.. _performance_features:

Performance and Features
------------------------

The eShield-Q Gateway and Firewall uses a purpose-built, hardened data plane
with |SecureKey (TM)| cryptography for bandwidths above 10 Gbps (AES-256-GCM).
Bandwidth scales up when the gateway is deployed on larger virtual machines with
more vCPUs, and the same appliance image serves every supported cloud.

The eShield-Q Gateway supports the following features and standards:

* IPsec VPN
   * Certificate based authentication using IKEv2
   * Route based site-to-site IPsec between gateways and third-party peers
   * Remote-access (dial-up) IPsec for laptops and phones (EAP-TLS, EAP-RADIUS,
     EAP-MSCHAPv2), with local users, RADIUS and LDAP / Active Directory
     authentication and MFA
   * Post-quantum key exchange (ML-KEM) and post-quantum pre-shared keys
   * High speed AES-256-GCM encryption (10 Gbps+)
* Access control list (ACL) based firewall
   * Stateful and stateless modes
   * Layer 2-4 filtering
* Domain Name System (DNS) + DNS Security Extensions (DNSSEC)
* Network Time Protocol (NTP)
* Syslog + authenticated/encrypted syslog over TLS
* Dynamic Host Configuration Protocol (DHCP)
* Certificate signing requests (CSR)
* Quantum entropy (QEaaS) reseeding the system's random pool
