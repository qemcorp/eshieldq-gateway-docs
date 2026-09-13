.. _authentication_profiles:

Authentication Profiles
=======================

A remote-access (dial-up) connection has to check a user's password somewhere.
An **authentication profile** is that "somewhere", with a name: one external
RADIUS server set, or one directory (LDAP / Active Directory), stored under a
name that connections refer to.

Each remote-access connection whose **Remote Authentication** is *EAP-RADIUS*
names exactly one profile. That is the whole model, and it is what lets one
gateway serve several populations at once — contractors against a partner's
RADIUS server, staff against your Active Directory — on the same appliance, at
the same time.

.. note::
   Earlier releases had a single gateway-wide authentication back end, so
   configuring a directory took over from an external RADIUS server and the two
   could not be used together. That restriction is gone. Existing configuration
   is carried forward untouched into the reserved ``legacy-radius`` and
   ``legacy-ldap`` profiles — no secret has to be re-entered — and existing
   connections keep authenticating against the same server they did before.

.. _authentication_profiles_model:

One profile per connection
--------------------------

The rules are short, and worth reading in full before you design a deployment:

* **A connection names one profile.** It is chosen on the connection, not
  globally, so two connections on one gateway can use different backends.
* **Local users are a connection of their own.** Remote Authentication
  *EAP-MSCHAPv2* authenticates against the gateway's local user database and
  uses no profile at all (see :ref:`remote_access_local_users`). Client
  certificates (*EAP-TLS*) likewise.
* **RADIUS and directory profiles coexist.** A gateway may hold several external
  RADIUS profiles and one directory profile at the same time.
* **One directory profile per gateway.** External RADIUS profiles are not
  limited this way; the directory limit is a property of how the gateway's
  authentication broker terminates the tunnelled EAP exchange.
* **A rejection is final.** The gateway never retries a user against a second
  profile — see :ref:`authentication_profiles_no_fallthrough`.

.. _authentication_profiles_managing:

Managing profiles
-----------------

Profiles live on the Web UI **VPN -> Remote Access** page, in the
**Authentication Profiles** section. The list shows each profile's name,
backend, whether it is served through the on-gateway broker, its servers, and
**which connections use it**.

.. image:: images/UI/RemoteAccess_Auth_Profiles.png
    :align: center
    :scale: 50%

|

* **Add Profile** creates one: give it a name, choose *External RADIUS* or
  *Directory (LDAP / AD)*, then fill in the same server form used elsewhere in
  this guide (:ref:`remote_access_radius`, :ref:`directory_auth`).
* The pencil icon edits a profile in place. A profile's **name and backend are
  fixed once created** — they are the identity connections refer to, so changing
  either would silently repoint every connection naming it.
* The trash icon deletes one. It is **disabled, with the reason on hover**, for
  a profile a connection still names, and for the two reserved profiles.

.. image:: images/UI/RemoteAccess_Auth_Profile_Create.png
    :align: center
    :scale: 50%

|

Naming a profile
~~~~~~~~~~~~~~~~

A name starts with a letter or digit and may contain letters, digits, ``.``,
``_`` and ``-``, up to 48 characters. Names are rendered into the gateway's
internal routing configuration, so anything else is refused when you save.

Reserved profiles
~~~~~~~~~~~~~~~~~

``legacy-radius`` and ``legacy-ldap`` hold whatever this gateway had configured
before profiles existed. They can be edited — the **Default RADIUS Profile** and
**Default Directory Profile** editors on the same page write to them — but they
are never renamed or deleted, because the older ``/api/ipsec/v1/radius`` and
``/api/ipsec/v1/ldap`` endpoints still read and write them. To take one out of
service, clear its servers rather than deleting it; the stored secret is kept so
re-enabling it needs no re-typed password.

.. _authentication_profiles_choosing:

Choosing a profile on a connection
----------------------------------

On the Web UI **VPN -> Connections** page, set **Remote Authentication** to
*EAP-RADIUS*. An **Authentication Profile** selector appears; it is required.
When the gateway holds exactly one profile it is preselected, so an upgrade from
a single-backend configuration needs no change. When there are two or more you
must choose: the gateway will not guess, because guessing means sending one
population's passwords to another population's server.

Selecting a profile on a connection whose Remote Authentication is not
*EAP-RADIUS* is refused — those methods do not consult a backend.

.. _authentication_profiles_no_fallthrough:

No fall-through: why a rejection is final
-----------------------------------------

The gateway does **not** try a second profile when the first refuses a user, and
this is deliberate rather than a limitation.

A RADIUS ``Access-Reject`` does not say *why*. "No such user" and "wrong
password" arrive as the same packet, distinguishable at best by a free-text
``Reply-Message`` that no standard defines. A gateway that "falls through on
unknown user" is therefore really falling through on *any* rejection it cannot
classify — which turns a wrong password on a strong backend into an accept on a
weaker one. That is a real, exploitable downgrade, so the gateway does not offer
it.

The same applies to infrastructure failures: a profile whose servers are all
unreachable rejects the attempt rather than trying somebody else's. Failover
happens **within** a profile, across the servers you listed, in the order you
listed them.

If you need two populations, give them two connections.

.. _authentication_profiles_limits:

Limits
------

.. list-table::
   :widths: 42 58
   :header-rows: 1

   * - Limit
     - Why
   * - One **directory** profile per gateway
     - The broker terminates the inner EAP tunnel against a single directory
       instance. A second directory profile is refused when you save it
   * - At most **5 servers** in a RADIUS profile served through the broker
     - The whole failover chain has to complete inside one authentication
       attempt's budget. A reply that arrives after that budget is answered into
       a window the VPN daemon has already abandoned
   * - At most **4 servers** in a directory profile
     - Every extra server is another timeout a single sign-in can wait through
   * - At most **16 profiles** in total
     - Each profile is a routing arm in the broker's configuration
   * - A RADIUS profile with **Source Interface = WAN** must be the only profile
     - See below

.. _authentication_profiles_wan:

The WAN-sourced RADIUS limitation
---------------------------------

A RADIUS profile whose **Source Interface** is *WAN* is **not** served through
the on-gateway broker. The broker runs alongside the appliance's management
stack and cannot send from a WAN address, which belongs to the high-performance
data plane; a WAN-sourced profile therefore keeps the older direct path from the
VPN daemon to your RADIUS server.

That path has one global server list, so such a profile is accepted **only when
it is the only remote profile on the gateway**. In the profile list it is
badged *direct (WAN)* rather than *brokered*.

If you need several backends and one of them must be reached over the WAN, the
options today are to source it from the **management** interface instead, or to
route to it from management. Support for WAN-sourced proxying is a planned
follow-up.

.. _authentication_profiles_api:

Using the REST API
------------------

* List profiles (never any secret): GET ``/api/ipsec/v1/aaa/profiles``
* Get one profile: GET ``/api/ipsec/v1/aaa/profiles/<name>``
* Create or replace a profile: POST ``/api/ipsec/v1/aaa/profiles``
* Delete a profile: DELETE ``/api/ipsec/v1/aaa/profiles/<name>``

``/api/ipsec/v1/radius`` and ``/api/ipsec/v1/ldap`` continue to work; they read
and write the two reserved profiles. Deleting through either is refused while a
connection still names that profile.

Secrets are **write-only** in both directions. A stored RADIUS shared secret is
reported only as the server's ``secret_configured`` flag, and a stored directory
bind password only as ``bind_password_configured``. Omit a secret when saving to
keep the stored one.

Using the console CLI
---------------------

The appliance CLI (see :ref:`common_operations`) manages profiles too::

   > aaa profile list
   > aaa profile show corp-radius
   > aaa profile set
   > aaa profile delete branch-radius

``aaa profile set`` prompts for the name, the backend and its servers.
``aaa profile show`` prints the same read model the API returns, so it can never
display a secret.
