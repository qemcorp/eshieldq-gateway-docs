.. _quick_start:

Quick Start
===========

This chapter takes a new eShield-Q Gateway from first boot to a working,
secured deployment. Each step links to the detailed chapter for that topic.

What you will need:

* An eShield-Q Gateway VM deployed in your cloud (Step 1).
* The cloud **Instance ID** of the VM (shown in your cloud console) — required
  to create the initial administrator.
* A browser that can reach the management interface over HTTPS.

Step 1 — Deploy the VM
----------------------

Deploy the gateway from your cloud marketplace with three network interfaces —
MGMT, WAN, and LAN. Choose a **Confidential VM** size where your cloud offers
one, so the running gateway is encrypted and attested by the CPU
(see :ref:`confidential_vm`).

Follow the guide for your cloud provider:

* :ref:`Azure <install_azure>` (:ref:`confidential sizes <azure_confidential>`)
* :ref:`Google Cloud <google_overview>` (:ref:`confidential sizes <google_confidential>`)
* :ref:`AWS <install_aws>` (:ref:`confidential sizes <aws_confidential>`)

.. note::
   Two sets of firewall rules affect the gateway:

   #. **Cloud network rules** (Azure NSG / AWS-GCP security groups or firewall
      rules) — the management interface needs **inbound TCP 443 (HTTPS) and
      TCP 22 (SSH)**; the WAN interface needs **inbound UDP 500, UDP 4500, and
      IP protocol 50 (ESP)** for IPsec.
   #. The gateway's own **firewall rules** (data plane ACLs), which default to
      **deny-all** (Step 5).

Step 2 — Create the initial administrator account
-------------------------------------------------

Browse to ``https://<management_ip_address>/``. Because no users exist yet,
*enter any character(s)* in the username and password fields select **Login** and
the initial Account Creation form opens.

Provide the administrator username, a password (14+ characters), and the VM's
**Instance ID**:

.. image:: images/UI/Initial_User_Create_v2.png
    :align: center
    :scale: 50%

|

See :ref:`initial_user` for the REST API and CLI variants.

Step 3 — Log in and set the security policy
-------------------------------------------

Log in as the administrator, then set the system security policy. OTP
enforcement is refused until every active administrator has enrolled in MFA,
so do these in order:

#. Enroll MFA for your own account under **My Account -> Multi-Factor Authentication**
#. Scan the QR code with an authenticator app, then confirm the code.
#. Make sure every other active administrator has enrolled too. On a new
   gateway you are usually the only one.
#. On **System -> Security**, enable **OTP enforcement** so all users require
   MFA, and confirm the token and password timeouts fit your policy.

See also:

* :ref:`op_enforce_mfa`
* :ref:`security_policy`
* :ref:`user_management`

Step 4 — Verify system status and interface roles
-------------------------------------------------

On **System -> Status & Health**, confirm all sub-systems (data plane, IKE daemon, HTTPS,
SSH) are healthy. On **Network -> Interfaces**, confirm the WAN and LAN roles
were assigned to the intended interfaces — at first boot the gateway gives WAN
to the first interface after management and LAN to the second, in the cloud's
network interface order (on Azure, the NICs named by the ``sk_wan_ip`` and
``sk_lan_ip`` VM tags), whatever their addresses. Roles can be re-assigned
only before any interface address, route, ACL rule or IPsec connection is saved
(reboot required).

For more details, see :ref:`network_setup`.

Step 5 — Open the firewall (data plane ACLs)
--------------------------------------------

.. warning::
   A new gateway forwards **no traffic**: the default ACL policy is
   deny-all on both LAN and WAN. Until you add permit rules, IPsec peers cannot
   reach the gateway and LAN hosts cannot send traffic through it. This does
   not affect the management interface.

At minimum, permit IKE and ESP on the WAN interface (UDP 500/4500 and protocol
ESP, addressed to the gateway's own WAN address) and permit the traffic you
intend to tunnel on the LAN interface. The tunneled traffic also needs WAN
rules scoped to the traffic selectors (the WAN lists see it before encryption
and after decryption, so LAN rules alone leave a tunnel that establishes and
carries nothing) -- add those in Step 7, **after** **VPN -> Active Sessions**
shows the tunnel established, because until an IPsec policy is installed a
WAN-output selector permit would let matching traffic leave in clear (see
:ref:`acl_scope`). See :ref:`acl_scope` for what the filter governs,
:ref:`setup_acl_rules` for UI steps and :ref:`example_acl_rules` for ready-made
rule sets.

Step 6 — Install certificates
-----------------------------

The gateway authenticates IKE peers with certificates (or EAP for remote
access) — pre-shared keys are not supported. Generate a CSR on the gateway, sign it with your CA, and upload the
signed certificate with usage ``IPSEC``. While you are at it, replace the
self-signed HTTPS certificate with a CA-signed one.

See also:

* :ref:`certificates`
* :ref:`https_certificates`

Step 7 — Bring up your first VPN
--------------------------------

* **Site-to-site tunnel** between two gateways or to a third-party peer:
  follow the end-to-end walkthrough in :ref:`site_to_site`.
* **Remote-access (dial-up) VPN** for laptops and phones: configure the
  gateway side in :ref:`remote_access_vpn`, then set up each client using
  :ref:`remote_access_clients`.

Step 8 — Verification
---------------------

* **VPN -> Active Sessions** shows the tunnel/session as *ESTABLISHED* with
  child SAs installed.
* Before adding any WAN selector permit, make sure the cloud or upstream
  firewall lets this gateway send **only** UDP 500/4500 and ESP to its peers
  on the WAN. A selector permit is a standing rule, and while a tunnel is down
  (a reboot, a peer that will not re-establish) the ACL alone would let
  matching traffic leave in the clear; the external egress filter is what
  stops it (see :ref:`acl_scope`).
* Then add the WAN selector permits deferred from Step 5: for a site-to-site
  tunnel, local network to remote network on WAN output and the reverse on WAN
  input, on **both** gateways; for remote access, between the virtual-IP pool
  and the local networks, on this gateway only.
* Traffic passes end-to-end (for example, ping a host across the tunnel).
* **Monitoring -> IPsec** counters increase while traffic flows
  (see :ref:`statistics`).

If something fails, see :ref:`troubleshooting`.
