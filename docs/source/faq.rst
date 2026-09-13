.. _faq:

Frequently Asked Questions
==========================

Deployment and networking
--------------------------

**Which ports must be open in my cloud firewall (NSG / security group)?**

* Management interface: TCP 443 (HTTPS) and TCP 22 (SSH).
* WAN interface: UDP 500 (IKE), UDP 4500 (IKE/NAT-T), and IP protocol 50
  (ESP).

**Why does no traffic pass even though everything looks configured?**

The firewall (data plane ACL) default is **deny-all** on both LAN and WAN. Add
permit rules before expecting any forwarded or tunneled traffic
(see :ref:`setup_acl_rules`). The management interface is not affected by the
data plane ACLs.

**Is IPv6 supported?**

Data plane addressing is IPv4 today; IPv6 support is planned
(see :ref:`network_setup`).

**How do I size the VM?**

Use at least 8 vCPUs with accelerated/ENA networking for high-bandwidth
workloads; throughput scales with vCPU count. Compute-optimized instance
types give the best results (see your cloud chapter). Note that Confidential
VM types reduce performance (see :ref:`confidential_vm`).

VPN
---

**Can I use a pre-shared key (PSK) instead of certificates?**

No. IKE peer authentication is certificate/EAP-based only — PSK
authentication is deliberately not supported for security reasons.
(Postquantum Preshared Keys — PPK, RFC 8784 — are different: they
*supplement* certificate authentication, see :ref:`post_quantum_safe_mlkem`.)
IKEv1 can be selected per connection for legacy interoperability, but IKEv2
is recommended and is required for EAP/remote-access authentication and
post-quantum key exchange.

**Which algorithms will the gateway negotiate?**

The **defaults** are CNSA-strength — AES-256-GCM, SHA-384, ECP-384 — and a
broader set can be selected per connection for interoperability: AES-128/192/
256 (CBC and GCM), SHA-256/384/512, DH groups MODP-2048/3072/4096,
ECP-256/384/521 and Curve25519, plus ML-KEM-768/1024 post-quantum key
exchange (ML-KEM-768 is pre-selected on connections created in the Web UI).
The gateway only negotiates what the connection is configured
with, so a peer offering algorithms outside the connection's proposals still
fails with "no matching proposal" — the most common interop failure with
unconfigured Windows clients (see :ref:`client_windows`). An optional
CNSA-only enforcement mode restricts configuration to CNSA v1.0 algorithms
(ECP-384+, MODP-3072+, SHA-384+).

**Can road-warrior laptops and phones connect without extra client
software?**

Yes. The native Windows IKEv2 client and strongSwan are validated against the
gateway; configuration guides are also provided for the native macOS and iOS
clients and for FortiClient. Per-client setup is in
:ref:`remote_access_clients`.

**Do I need a RADIUS server for remote-access users?**

No. EAP-MSCHAPv2 against the on-gateway local user database works without any
external server (see :ref:`remote_access_local_users`). RADIUS adds central
credential management, MFA challenges, and accounting.

**How many remote-access clients can connect?**

Each client leases a virtual IP from the connection's address pool, so the
pool size is the practical limit — size the pool (e.g. a ``/24`` for ~250
clients) to your user population (see :ref:`remote_access_pools`).

Management and security
-----------------------

**Why deploy the gateway as a Confidential VM?**

Because it takes the cloud host out of your trust boundary. On an AMD SEV-SNP
Confidential VM the gateway's memory is encrypted with a key held in the
processor, so neither the hypervisor nor the cloud operator can read the keys,
configuration or traffic of the running appliance, and the platform attests the
instance at enrollment (see :ref:`confidential_computing`). It is available on
Azure, AWS and Google Cloud (see :ref:`confidential_vm`).

**Is the management connection post-quantum safe?**

Yes. HTTPS to the Web UI and REST API offers hybrid P-384 + ML-KEM-1024 key
exchange first, and SSH offers hybrid X25519 + ML-KEM-768 first. A browser or
client that supports ML-KEM is protected automatically; one that does not falls
back to the classical algorithm (see :ref:`pqc_stack`).

**Where does the gateway get its randomness?**

From Quantum eMotion's quantum entropy service (QEaaS), delivered to the
appliance over an authenticated, encrypted channel and used to seed every key,
nonce and one-time password it generates. The gateway consumes this entropy; it
does not supply entropy to other systems (see :ref:`quantum_entropy`).

**How are my keys protected while the gateway is running?**

The patent-pending SecureKey Cryptographic Library keeps every key protected in
memory for its whole lifetime and guarded by hardware memory protection, so a
memory dump or a side channel does not yield a usable key. This applies to
VPN, HTTPS, SSH and entropy-service keys alike (see :ref:`securekey_library`).

**I lost my administrator password — how do I recover?**

There is no password-recovery backdoor. If another administrator account
exists, it can be used to reset your credentials. Keeping at least two
administrator accounts is recommended; the system always requires at least
one (the last administrator cannot be deleted).

**Why is my API session rejected after 30 minutes?**

Session tokens expire after the configured token timeout (default 30
minutes). Log in again, or adjust ``token_timeout_sec`` in the security
policy (see :ref:`security_policy`).

**Why can't I retrieve a password / RADIUS secret / PPK I configured?**

All secrets are **write-only** by design: they are stored encrypted and never
returned by any API or UI view. To change one, write a new value.

**Is there a configuration backup / restore?**

There is no single-click backup today. All configuration is readable through
the REST API (connections, pools, ACL rules, users, settings), so it can be
recorded and re-applied with scripts or the ``eshieldq-gateway-client`` Python library —
recommended before software updates (see :ref:`op_software_update`).

**What is the difference between the admin and operator roles?**

Administrators have full read/write access. Operators are read-only for
monitoring: they can view configuration and statistics but cannot change
anything, and have no access to user management, security settings, or audit
logs (see :ref:`roles_and_permissions`).

**What does the device license control?**

Software updates. The signed license carries the ``swupdate`` entitlement and
the update channel the device may follow; a missing, expired or revoked license
stops the gateway obtaining updates until enrollment is re-run. VPN, firewall
and entropy features are not licence-gated. Check **System -> License** in the
Web UI or GET ``/api/identity/v1/status`` (see :ref:`device_license`).

Updates
-------

**What happens if a software update fails or power is lost mid-install?**

Updates install to a standby image while the running image is untouched. If the
install does not complete, the system boots the previous version and the
update can simply be retried (see :ref:`updates`).
