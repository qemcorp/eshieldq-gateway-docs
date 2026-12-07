.. _remote_access_vpn:

Remote-Access (Dial-up) VPN
===========================

In addition to site-to-site IPsec (see :ref:`ipsec_setup`), the eShield-Q Gateway
acts as a **remote-access (dial-up) IKEv2 responder**: individual road-warrior
clients — laptops and phones running the native Windows, macOS/iOS, or
strongSwan clients, or FortiClient — dial in, authenticate a *user* (not just a
peer), and are handed a **virtual IP** from an address pool along with pushed
DNS settings and split-tunnel routes.

.. image:: images/remote_access_topology.svg
    :align: center
    :width: 100%
    :alt: Remote users on the internet dial in to the eShield-Q Gateway over IKEv2, receive a virtual IP, and reach the protected LAN; users are authenticated locally, by RADIUS or by LDAP / Active Directory

|

A remote-access connection is an ordinary IPsec connection with **Remote Access
(Dial-up)** enabled: the gateway listens as ``%any`` (accepts any client
address) and each dial-in produces its own Child SA. All the strong defaults of
the site-to-site path apply — IKEv2, AES-256-GCM, ECP-384, MOBIKE, ML-KEM
post-quantum key exchange (RFC 9370) — with IKE fragmentation and DPD enabled
so native clients interoperate out of the box. Clear the additional KEM on the
connection for client software that cannot negotiate RFC 9370 (see
:ref:`remote_access_clients`).

The remote-access screens are grouped under the Web UI **VPN** section: *Active Sessions*, *Connections*,
and *Remote Access* (which collects *Address Pools*, *Authentication Profiles*,
and *Local Users*).

.. _remote_access_auth_methods:

Client Authentication Methods
-----------------------------

Remote-access clients are authenticated with an **EAP** method, selected per
connection in the **Remote Authentication** field. Three methods are supported:

* **EAP-TLS (client certificate)** — ``eap-tls``. Each client presents an X.509
  client certificate, reusing the existing certificate lifecycle
  (see :ref:`ipsec_certificates` and :ref:`certificates`). Strongest
  option; no passwords. Select the CA that issues your clients' certificates in
  **Peer CA Certificates**; a client certificate from any other CA is refused.
* **EAP-RADIUS (username / password)** — ``eap-radius``. The gateway checks the
  client's credentials against the **authentication profile this connection
  names** — an external RADIUS server set, or your directory. This is the
  standard interoperability path for the **native Windows, macOS/iOS, and
  FortiClient** clients, and it supports RADIUS-driven MFA (Access-Challenge)
  and accounting. With an external RADIUS server, the client and the server
  choose the EAP method: use :ref:`PEAP or EAP-TTLS <remote_access_radius_eap>`.
  See :ref:`authentication_profiles` and :ref:`remote_access_radius`.
* **EAP-MSCHAPv2 (local users)** — ``eap-mschapv2``. Username/password
  authentication against an **on-gateway local user database**, with no RADIUS
  server required. See :ref:`remote_access_local_users`.

Username/password authentication can also be served directly from your **LDAP or
Active Directory** server, with no RADIUS server anywhere: set the connection to
*EAP-RADIUS* and point it at a directory profile, and the gateway authenticates
against it using an on-appliance broker. VPN accounts are then the accounts you
already manage, and group membership decides who may connect. See
:ref:`directory_auth`.

Directory and external-RADIUS backends **coexist on one gateway** and are chosen
per connection, so different populations can be authenticated differently on the
same appliance. See :ref:`authentication_profiles`.

.. _remote_access_connection:

Creating a Remote-Access Connection
------------------------------------

.. note::
    The data-plane firewall is deny-all by default. A remote-access gateway needs
    WAN permits for IKE and ESP in **both** directions -- from any client address
    (``0.0.0.0/0``) to its own WAN address on WAN input, and from its WAN address
    back to any client on WAN output, since the WAN lists are independent and the
    gateway's IKE replies and outbound ESP would otherwise be dropped -- and, once
    clients connect, WAN and LAN rules between the virtual-IP pool and the local
    networks (the WAN lists see client traffic after decryption and before
    encryption). See :ref:`acl_scope` and :ref:`example_acl_rules`.

Create or edit a connection from the Web UI **VPN -> Connections** page.
In the connection drawer set **Remote Access (Dial-up)** to *Enabled*, leave the
**Remote Gateway** empty (the gateway responds to ``%any``), and choose the
**Remote Authentication** method:

.. image:: images/UI/RemoteAccess_Connection_Create.png
    :align: center
    :scale: 50%

|

For *EAP-RADIUS*, set **EAP Identity** to ``%any`` to accept any username, or to
a pattern such as ``*@corp.com`` to accept only matching ones. The gateway then
asks each client for its username and sends that to the RADIUS server.

Expand the **Remote Access** section to attach one or more **Virtual-IP Pools**.
Clients that establish on this connection are leased an address from the
selected pool(s); the connection's Phase 2 traffic selectors define the
split-tunnel networks reachable over the tunnel. A **+ New Pool** shortcut
creates a pool inline (see :ref:`remote_access_pools`):

.. image:: images/UI/RemoteAccess_Connection_Pools.png
    :align: center
    :scale: 50%

|

Saved connections are listed on the **VPN -> Connections** page, where
they are activated (loaded into the data plane), edited, or deleted. A
remote-access connection must be **activated** before clients can dial in:

.. image:: images/UI/RemoteAccess_Saved_Connections.png
    :align: center
    :scale: 50%

|

Using the REST API:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``POST /api/ipsec/v1/connections``
     - Create a connection (set ``remote_access = true`` and ``remote_auth_method``;
       for ``eap-radius`` also ``eap_id``)
   * - ``PUT /api/ipsec/v1/connections/<conn_name>``
     - Modify a connection
   * - ``POST /api/ipsec/v1/connections/loaded/<conn_name>``
     - Activate a connection
   * - ``DELETE /api/ipsec/v1/connections/loaded/<conn_name>``
     - Deactivate a connection
   * - ``GET /api/ipsec/v1/connections``
     - List saved connections
   * - ``GET /api/ipsec/v1/connections/loaded``
     - List active connections

.. _remote_access_pools:

Virtual-IP Address Pools
------------------------

An address pool is the range of virtual IPs leased to dial-up clients, plus the
network configuration pushed to them. Manage pools on the Web UI
**VPN -> Remote Access** page (Address Pools section):

.. image:: images/UI/RemoteAccess_Pool_Create.png
    :align: center
    :scale: 50%

|

Each pool defines:

* **Pool Name** — referenced from a remote-access connection.
* **IP Subnet** — the virtual-IP range (e.g. ``10.66.0.0/24``).
* **DNS Servers** — pushed to the client for name resolution over the tunnel.
* **DNS Search Domains** — split-DNS search domains pushed to the client.

Using the REST API:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``POST /api/ipsec/v1/pools``
     - Create a pool
   * - ``PUT /api/ipsec/v1/pools/<pool_name>``
     - Modify a pool
   * - ``DELETE /api/ipsec/v1/pools/<pool_name>``
     - Delete a pool
   * - ``GET /api/ipsec/v1/pools``
     - List pools

.. _remote_access_radius:

RADIUS Servers (EAP-RADIUS)
---------------------------

When a connection uses **EAP-RADIUS** and names a RADIUS profile, the gateway
forwards client EAP credentials to that profile's servers. Multiple servers form
an **ordered failover list**: the gateway tries the first server and fails over
to the next if it is unreachable, so a dead primary does not lock users out.
Failover happens *within* a profile only — a rejected user is never retried
against a different profile (:ref:`authentication_profiles_no_fallthrough`).

.. _remote_access_radius_eap:

.. warning::
   **Use PEAP or EAP-TTLS with an external RADIUS server.** The EAP method runs
   between the client and your RADIUS server; the gateway only relays it, in
   RADIUS packets that are not encrypted: across the WAN when the **Source
   Interface** is *WAN*, across the management network when it is
   *Management*. The shared secret signs those packets but does not hide the
   EAP data (RFC 3579, section 4), so only a tunneled method keeps the password
   off that path:

   * **PEAP** or **EAP-TTLS**, with clients that validate the RADIUS server's
     certificate. :ref:`remote_access_clients` gives each client's setting.
   * Not **EAP-MSCHAPv2** alone: a captured exchange can be cracked offline
     (Microsoft Security Advisory 2743314).
   * Not **EAP-GTC** alone: the password is sent in clear.

   The gateway does not choose or enforce the method. The Web UI repeats this
   warning on the RADIUS server form, and on a connection that names an
   external RADIUS profile. Local users (*EAP-MSCHAPv2*) are not affected: the
   gateway runs that method itself, inside IKE.

Configure servers in a profile (**VPN -> Remote Access -> Authentication
Profiles -> Add Profile**, backend *External RADIUS*).

.. image:: images/UI/RemoteAccess_RADIUS_Servers.png
    :align: center
    :scale: 50%

|

For each server configure the **Server Address**, **Shared Secret**, and the
**Auth**/**Acct** ports (defaults 1812/1813). Use the up/down controls to set
failover order and **Add Server** for additional servers. Global options are the
**Source Interface** the gateway sends RADIUS requests from, the **NAS
Identifier**, and a **RADIUS Accounting** toggle that sends Accounting Start and
Stop records for each remote-access session to the servers' accounting port.
MFA challenges (RADIUS Access-Challenge) are part of authentication and work
whether or not accounting is enabled.

.. note::
   **Enabling accounting takes effect at the next reboot.** The IKE service
   reads the accounting setting once, when it starts, and restarting it to pick
   the change up would disconnect every VPN session currently established. The
   gateway therefore saves the setting and applies it at the next boot; plan the
   reboot in a maintenance window (see :ref:`system_reboot`). Disabling
   accounting takes effect immediately.

.. note::
   **A shared secret must be 16 to 128 characters.** It is all that protects
   the exchange with the RADIUS server: a short one can be guessed offline from
   a single captured request, and with it an attacker can accept any user.
   Generate a random secret of 22 characters or more and enter the same value
   on the RADIUS server. A secret saved before this minimum keeps working until
   you replace it.

.. note::
   Per-server **shared secrets are write-only**: they are never returned by the
   API or shown in the UI. Secret fields are blank on edit ("leave blank to
   keep"). Enter a value only to set or replace it.

Through the REST API, a RADIUS configuration is the ``radius`` body of a
profile under ``/api/ipsec/v1/aaa/profiles`` (:ref:`authentication_profiles_api`).

.. _remote_access_local_users:

Local VPN Users (EAP-MSCHAPv2)
------------------------------

For deployments without a RADIUS server, the gateway can authenticate dial-up
users against a **local user database** using EAP-MSCHAPv2. Manage users on the
Web UI **VPN -> Remote Access (Local Users)** page:

.. image:: images/UI/RemoteAccess_Local_Users.png
    :align: center
    :scale: 50%

|

Each user has a **Username** and a **Password**, and receives a virtual IP from
the connection's address pool (for a fixed address, see
:ref:`remote_access_static_ip`). Attach a connection with **Remote
Authentication** set to *EAP-MSCHAPv2 (local users)* to authenticate against
this database.

.. note::
   User **passwords are write-only**: they are stored encrypted, never returned
   by the API, and only entered in this form. Re-submitting a username with a
   new password updates it.

.. _remote_access_local_user_lockout:

Repeated wrong passwords
~~~~~~~~~~~~~~~~~~~~~~~~

The gateway limits password guessing against local users. After repeated wrong
passwords for a username, or from one client address, further attempts from
that address are refused for a few minutes, and the client gets the same failure
as for a wrong password.

Each refusal is recorded as a line starting ``sk-eap-lockout`` in the IPsec log
(``GET /api/sys/v1/logs/ipsec``), naming the username and the address.

This applies to EAP-MSCHAPv2 local users. For stronger protection, authenticate
users through RADIUS with multi-factor authentication.

Using the REST API:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``POST /api/ipsec/v1/users``
     - Add or update a user
   * - ``DELETE /api/ipsec/v1/users/<username>``
     - Delete a user
   * - ``GET /api/ipsec/v1/users``
     - List users (no passwords)

.. _remote_access_static_ip:

Static Per-User IP Address
--------------------------

A user who must always have the same virtual IP (for firewall rules, for
example) authenticates through RADIUS. The RADIUS server returns a
``Framed-IP-Address`` attribute and the gateway assigns exactly that address,
whatever the client asked for. Set the connection's pool to the reserved name
``radius`` so the server-supplied address is used instead of a pool lease.

Local users always receive a dynamic address from the pool.

.. _remote_access_client_profile:

Client Profile Export
---------------------

To simplify client provisioning, the gateway can derive an importable **client
profile** from a saved remote-access connection — the server address, client
identity, authentication type, and split-tunnel networks — so operators do not
have to transcribe settings onto each device.

Using the REST API:

* Export a client profile: ``GET /api/ipsec/v1/connections/<conn_name>/client-profile``

For an *EAP-RADIUS* connection that uses an external RADIUS server, the profile
sets neither the EAP method nor the RADIUS server's identity; configure both as
in :ref:`remote_access_clients`.

.. _remote_access_sessions:

Monitoring and Disconnecting Sessions
-------------------------------------

Active dial-up sessions appear alongside site-to-site SAs on the Web UI
**VPN -> Active Sessions** page. Remote-access sessions are tagged **Remote
Access** and show the authenticated **User / Identity** and the **Assigned VIP**
leased from the pool:

.. image:: images/UI/RemoteAccess_Active_Sessions.png
    :align: center
    :scale: 50%

|

An operator can forcibly disconnect an individual client from the row's Actions
menu (terminating that IKE session by its unique id).

Using the REST API:

* List active SAs (includes ``assigned_vips`` and the remote identity):
  ``GET /api/ipsec/v1/sas``
* Disconnect a single session: ``POST /api/ipsec/v1/sas/terminate-session/<unique_id>``

IKE Protection (Admission Control)
----------------------------------

**VPN → Advanced → IKE Protection**

Every IKE handshake costs the gateway work — a Diffie-Hellman exchange and a
slot of memory — *before* the client has proved anything about itself. These
settings decide how much of that work an unauthenticated source can make the
gateway do, and they ship at values chosen for the four-vCPU reference
appliance. Change them when your deployment does not match those assumptions,
in either direction.

The two failure shapes to keep in mind:

**Too tight** — A large site behind one corporate NAT reaches the gateway from a
single source address. If ``block_threshold`` is below the number of
simultaneous handshakes that site produces, the extra ones are *discarded with
no notify* — from the client that is indistinguishable from a dead gateway, and
nothing in the UI says so. Estimate the number as arrival rate × handshake
duration: a 500-user site reconnecting over half a minute is tens of concurrent
handshakes, not hundreds.

**Too loose** — Raising the global ceiling lets more unauthenticated state
accumulate than the appliance can clear, and a flood then delays the
authentications of legitimate users rather than being refused. The shipped 512
is sized for two CPUs.

How the controls fire, in order
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

1. **Cookie challenge** (``cookie_threshold``, ``cookie_threshold_ip``). Once
   the number of half-open handshakes passes a threshold, the gateway answers
   new ones with a cookie instead of allocating state. A legitimate client
   simply repeats its request with the cookie and proceeds — one extra round
   trip. This is the cheap, non-destructive defense, which is why it triggers
   early. It binds the *source address*, not the NAT port, so every client
   behind one NAT is challenged individually.
2. **Per-source drop** (``block_threshold``). Beyond this many half-open
   handshakes from one address, further ones are discarded silently. A backstop
   for a source that answers cookies and keeps going, not a first line.
3. **Global ceiling** (``init_limit_half_open``). Beyond this many half-open
   handshakes in total, new ones are discarded regardless of source. This is
   the limit that carries the load.
4. **Total tunnels** (``ikesa_limit``). A cap on established IKE SAs. Unlimited
   by default; set it when you need a hard concurrent-user ceiling.

The order matters, and the UI will refuse a configuration that breaks it — for
example a per-source cookie threshold at or above the global one, which would
mean the per-source challenge can never fire. Refusing is deliberate: the IKE
daemon would otherwise adjust such a value by itself, leaving the number in
force different from the number you configured.

.. note::

   ``block_threshold`` cannot be set to 0. Zero does not disable the per-source
   drop — the daemon converts it to the tightest possible limit. To make it
   effectively inert, set a high value.

.. warning::

   **Applying admission-control changes disconnects every VPN session** — The
   cookie thresholds, ``block_threshold``, ``init_limit_half_open``,
   ``init_limit_job_load`` and ``ikesa_limit`` are read by the IKE daemon only
   when it starts, so they take effect on **Apply**, which restarts it. Every
   connected remote-access client is disconnected and reconnects, and
   site-to-site tunnels renegotiate. Nothing else on the appliance is affected.

   Saving does *not* restart anything. The page shows which settings are waiting
   on a restart, so you can schedule it. ``half_open_timeout`` and everything
   under Negotiation Timing take effect on save, with no interruption.

Negotiation timing
~~~~~~~~~~~~~~~~~~

``retransmit_timeout``, ``retransmit_base``, ``retransmit_tries``,
``retransmit_jitter`` and ``retransmit_limit`` together decide how long the
gateway keeps retrying an unanswered IKE message before giving up. The page
shows the resulting total as **Negotiation timeout** — 165 seconds at the
defaults — which is the number comparable to other vendors' IKE negotiation
timeout. These also govern dead-peer detection and rekeying, so a very long
total means a peer that has gone away is noticed very late.

``nat_keepalive`` (20 seconds by default) holds NAT mappings open for clients
behind NAT. ``fragment_size`` (1280 bytes) bounds IKEv2 fragments; lower it if a
path drops IP fragments. Windows, macOS and iOS clients require fragmentation
for the large certificate and EAP payloads of a dial-up handshake, so do not
disable it on the connection.

Changes here apply to IKE SAs established *after* the save; existing tunnels
keep the values they were created with.

``half_open_timeout`` is the exception in the admission group: it applies on
save, and it must stay above the slowest legitimate authentication. A RADIUS
failover legitimately takes about 24 seconds, which is why the minimum is 25.

Restoring the shipped settings
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

**Restore defaults** discards your configuration and returns the appliance to
the profile the image ships. Like any other change, the load-time half takes
effect on the next Apply.

Your settings survive reboots and in-place appliance updates: they are stored in
the appliance database and re-applied before the IKE daemon starts.

API
~~~

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/ipsec/v1/ike/settings``
     - Read the settings, what the daemon actually loaded, and what is pending
   * - ``PUT /api/ipsec/v1/ike/settings``
     - Save (applies the reload-scoped half immediately, never restarts)
   * - ``POST /api/ipsec/v1/ike/settings/apply``
     - Apply the pending load-time settings (restarts the IKE daemon, drops every session)
   * - ``DELETE /api/ipsec/v1/ike/settings``
     - Restore the shipped settings

Client Interoperability
-----------------------

Step-by-step configuration guides for each client — including the required
Windows PowerShell crypto settings, Apple profiles, strongSwan configuration,
and RADIUS server examples — are in :ref:`remote_access_clients`. The native
Windows client and strongSwan are validated against the gateway; the macOS,
iOS and FortiClient guides are provided for configuration.

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - Client
     - Recommended gateway auth method (EAP method with external RADIUS)
   * - Windows native IKEv2
     - EAP-RADIUS (PEAP), or EAP-MSCHAPv2 (local users)
   * - macOS / iOS native
     - EAP-RADIUS (PEAP), or EAP-TLS
   * - FortiClient
     - EAP-RADIUS (EAP-TTLS; 7.4.3+ on Windows, macOS, Linux), or EAP-MSCHAPv2
       (local users)
   * - strongSwan / Linux
     - EAP-TLS, EAP-RADIUS (PEAP or EAP-TTLS), or EAP-MSCHAPv2 (local users)

Next Steps
----------
Certificate management for EAP-TLS clients see :ref:`certificates`.
Session monitoring see :ref:`system_monitoring`.
