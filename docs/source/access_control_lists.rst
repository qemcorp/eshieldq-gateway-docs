.. _acl_setup:

Access control lists
====================

Access Control Lists (ACLs) control which traffic the eShield-Q Gateway permits
on its LAN and WAN interfaces. Rules match packet fields such as addresses,
protocols and ports. The default policy is **deny-all**: a newly deployed gateway
passes no traffic until you add rules. Rules persist across reboots and software
updates.

ACLs complement the protections described in :ref:`security_architecture`:
:ref:`quantum entropy <quantum_entropy>`, :ref:`post-quantum cryptography across
VPN, HTTPS and SSH <pqc_stack>`, patent-pending :ref:`SecureKey runtime key
protection <securekey_library>`, and :ref:`Confidential Computing on Azure, AWS
and Google Cloud <confidential_computing>`.

Rule types
----------

Choose the rule type according to the packet fields you need to match:

* **IP rules** match IP addresses and other Layer 3 and Layer 4 fields, including
  protocols and ports. They support stateless and stateful filtering.
* **MAC/IP rules** match MAC or IP addresses and offer better performance than
  IP rules. They are stateless and apply only to packets arriving on an
  interface.

.. _acl_scope:

How firewall filtering works
----------------------------

IP rules apply to the **LAN** or **WAN** interface in either direction:
**input** for arriving packets and **output** for departing packets. MAC/IP
rules are **ingress-only** and have no direction setting.

Traffic covered by the rules
~~~~~~~~~~~~~~~~~~~~~~~~~~~~

The rules govern three kinds of traffic:

* **Traffic addressed to the gateway.** This includes IKE (UDP 500 and 4500) and
  ESP traffic used to establish and carry IPsec tunnels. A peer cannot establish
  a tunnel unless the WAN-input rules permit its IKE traffic.
* **Traffic carried through a tunnel.** This includes packets arriving on the
  LAN that match a tunnel's traffic selectors and decrypted packets leaving
  towards the LAN. The WAN rules also check this traffic before encryption and
  after decryption.
* **Cleartext traffic arriving on the WAN.** IPsec policy does not drop this
  traffic on ingress. The WAN-input rules, LAN-output rules and routing table
  determine whether it reaches the LAN.

Keep WAN-input permits limited to IKE and ESP from your peers, plus the protected
network permits described in :ref:`acl_ipsec_traffic`. Restrict WAN ingress in
cloud network rules or an upstream firewall so that cleartext packets matching
the protected networks never reach the gateway.

.. _acl_mgmt_note:

Management access
~~~~~~~~~~~~~~~~~

The **Management Interface** is outside the ACL configuration. Its access is
controlled separately by the gateway's management protection settings; LAN and
WAN ACL rules do not affect it.

.. _acl_stateful:

Stateful and stateless rules
~~~~~~~~~~~~~~~~~~~~~~~~~~~~

IP rules support three actions:

* **Deny** drops matching packets.
* **Permit** admits matching packets in the rule's direction. Replies to a TCP
  or UDP flow need a separate permit in the opposite direction.
* **Permit-Reflect** creates a session for the permitted flow and automatically
  admits its replies in the opposite direction while the session exists. A new
  connection initiated from the other side still needs its own permit rule.

Use **Permit-Reflect** for client/server traffic where only one side should
initiate connections. MAC/IP rules support only stateless deny and permit
behavior; they do not create sessions.

.. _acl_ipsec_traffic:

Allowing IPsec traffic
----------------------

A tunnel needs rules for both the traffic that establishes it and the protected
traffic it carries. Permitting IKE and ESP alone can leave a tunnel established
but unable to carry traffic.

Tunnel establishment traffic
~~~~~~~~~~~~~~~~~~~~~~~~~~~~

On the WAN, permit IKE (UDP 500 and 4500) and ESP in **both directions**. Use the
gateway's **own WAN address** as the local end of each rule so the permits do not
admit traffic addressed to the LAN. Connections configured with another local
IKE port also need a permit for that port.

Set the remote end according to the connection type:

* **Site-to-site:** restrict it to the peer gateway's address.
* **Remote access (dial-up):** use ``0.0.0.0/0`` and allow any peer source port.
  Clients can connect from changing addresses and from behind NAT.

The :ref:`Python examples <example_acl_rules>` show how to scope these rules.

Protected network traffic
~~~~~~~~~~~~~~~~~~~~~~~~~

Add rules scoped to the tunnel's traffic selectors on **both LAN and WAN**:

* From the local network to the remote network: permit **LAN input** and
  **WAN output**. The WAN-output check occurs before encryption.
* From the remote network to the local network: permit **WAN input** and
  **LAN output**. The WAN-input check occurs after decryption.

A WAN-input selector permit cannot distinguish decrypted tunnel traffic from a
cleartext packet arriving with the same addresses. Restrict WAN ingress upstream
to IKE and ESP from your peers so matching cleartext packets cannot reach that
permit.

LAN-to-WAN protection
~~~~~~~~~~~~~~~~~~~~~

While an IPsec policy is installed, traffic that matches no IPsec policy is
dropped on WAN egress regardless of the ACL. An ACL permit therefore cannot open
an internet breakout in that state.

The IPsec policy exempts its own control traffic from this protection: UDP with
port 500 at both ends, UDP with port 4500 at both ends, ESP and AH. These packets
bypass the policy from any address. A LAN host could therefore send them in
cleartext through a WAN-output selector permit.

Add **WAN-output deny rules** from the local networks at a higher priority than
the selector permit for:

* UDP source port 500 to destination port 500.
* UDP source port 4500 to destination port 4500.
* ESP.
* AH.

Match the UDP ports exactly. A range of 500-4500 would also deny legitimate
application traffic before encryption.

Tunnel lifecycle and upstream filtering
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

The WAN-egress protection above depends on an installed IPsec policy. Before the
first connection is configured, WAN egress relies on ACL rules alone.

Follow this order when adding or removing selector permits:

#. Add WAN selector permits only after the tunnel **reports established**.
   In **VPN -> Active Sessions**, confirm the IKE SA is *ESTABLISHED* and the
   child SA is installed. Activating a connection only starts negotiation.
#. Keep all selector permits scoped to the protected networks.
#. **Before deactivating or deleting the last tunnel**, remove the selector
   permits in both WAN directions and the matching LAN rules.

ACL rules survive a reboot, but deactivated connections are not reloaded. If
selector permits remain, they can admit cleartext traffic after a restart
without an IPsec policy protecting it. The WAN-input permit can then allow a
matching cleartext packet towards the LAN.

The same exposure exists after every reboot while the tunnel re-establishes.
If the peer is unreachable or authentication fails, the tunnel may never return
while the permits remain active.

**Back every static WAN-output selector permit with upstream egress filtering.**
Configure cloud network rules or an upstream firewall to pass only IKE and ESP
to the peer on WAN egress. This blocks cleartext traffic to the protected
networks while the tunnel is unavailable. Keep WAN-input permits as narrow as
your peers allow and retain the upstream ingress restrictions described above.

.. _acl_ordering:

Rule priority and validation
----------------------------

Priority ordering
~~~~~~~~~~~~~~~~~

When several rules match a packet, the rule with the **highest priority value**
wins. A deny at priority 900 overrides a permit at priority 500; a deny at
priority 100 is shadowed by that permit. Leave gaps between priorities so you
can insert rules later.

To change priorities safely through the REST API, replace the complete IP rule
set with ``PUT /api/acl/v1/rules/ip``. A delete followed by an add leaves a window
in which a previously shadowed rule can win. If the add fails, the deleted rule
remains missing. Rule matching for deletion ignores priority.

The Web UI **Edit** action submits the complete rule set in one ``PUT`` request.
Use the same approach when changing a deny that protects traffic.

.. _acl_refused:

Invalid rule fields
~~~~~~~~~~~~~~~~~~~

A rule's protocol is an IP protocol number from 0 to 255; 0 matches any
protocol. The Web UI names common protocols. For any other protocol, choose
**Other (enter number)**, and in the REST API set ``proto``. The table lists the
numbers of common protocols.

.. _acl_protocol_numbers:

.. list-table:: Common IP protocol numbers
   :header-rows: 1
   :widths: 70 30

   * - Protocol
     - Number
   * - *Any*
     - 0
   * - ICMP
     - 1
   * - IGMP
     - 2
   * - IP-in-IP
     - 4
   * - TCP
     - 6
   * - UDP
     - 17
   * - IPv6 encapsulation
     - 41
   * - GRE
     - 47
   * - ESP
     - 50
   * - AH
     - 51
   * - ICMPv6
     - 58
   * - EIGRP
     - 88
   * - OSPF
     - 89
   * - PIM
     - 103
   * - VRRP
     - 112
   * - L2TPv3
     - 115
   * - SCTP
     - 132

.. note::

   SCTP carries ports, but the filter matches ports only for TCP and UDP. An SCTP
   rule must keep both ranges at ``0-0`` or ``0-65535``, and it matches all SCTP
   traffic between its addresses.

The Web UI and REST API check each rule before storing it. Invalid combinations
are refused with **HTTP 422** and a reason:

* **Port ranges:** the first value must not exceed the last value.
* **TCP and UDP:** source and destination ranges match ports.
* **ICMP and ICMPv6:** the source range matches the message **type** and the
  destination range matches the **code**. Both use values from 0 to 255.
* **Other protocols:** ESP, AH, GRE and protocol 0 (*any*) have no ports the
  filter can inspect. Keep both ranges at ``0-0`` or ``0-65535``. Narrower ranges
  can produce rules that never match or match all traffic for the protocol.
* **TCP flags:** TCP Mask and TCP Value apply only to TCP (protocol 6). The value
  may set only bits compared by the mask. Leave both at 0 for other protocols.
* **Interface role:** use WAN or LAN. The :ref:`Management Interface
  <acl_mgmt_note>` is outside the ACL configuration.

Rules saved by older releases remain listed and are loaded at boot even if they
fail these checks. Delete an invalid rule from the table or replace the complete
IP rule set with ``PUT /api/acl/v1/rules/ip``.

.. _acl_self_lockout:

Tunnel lockout protection
~~~~~~~~~~~~~~~~~~~~~~~~~

The gateway also checks whether a change would block the traffic needed to
establish or re-establish tunnels. A wildcard WAN-input deny can cut that traffic
and the management path needed to undo the change.

The check covers a **WAN-input Deny** with source ``0.0.0.0/0`` whose destination
includes the gateway's own WAN address and which matches any of the following:

* Protocol *any*.
* UDP with a destination range covering a configured connection's local IKE
  port (500 and 4500 by default, or another configured local port).
* ESP (protocol 50) or AH (protocol 51).

For each configured connection, the gateway evaluates the resulting list in
priority order. If the peer's tunnel traffic would hit such a deny, the request
is refused with **HTTP 409**. The response identifies the rule, affected traffic
and connections. A refused ``PUT`` applies none of the submitted rules.

With no connection configured, a wildcard deny is still refused unless
higher-priority IKE and ESP permits shadow it. This protects the first tunnel
configured later.

Permitted configurations
^^^^^^^^^^^^^^^^^^^^^^^^

The lockout check allows:

* Denies with a source narrower than ``0.0.0.0/0``, including a deny targeting
  one peer.
* A wildcard deny shadowed by higher-priority **Permit** or **Permit-Reflect**
  rules for the peer's IKE and ESP. For remote-access or FQDN peers, those permits
  must also use source ``0.0.0.0/0``.
* Denies whose destination does not include the gateway's own WAN address.
* Lists without an IKE permit. A new gateway starts in this deny-all state;
  configure the permits described in :ref:`acl_ipsec_traffic`.

Resolving a rejected change
^^^^^^^^^^^^^^^^^^^^^^^^^^^

To keep a deny, narrow its source to the peer's address, or submit higher-priority
permits for the peer's IKE (UDP 500 and 4500) and ESP together with the deny in
one ``PUT`` request. Include any additional configured local IKE port.

Deleting a permit is checked too. If its removal would expose a wildcard deny
that blocks a peer's tunnel traffic, ``DELETE`` returns **HTTP 409** and leaves
the permit in place. The response names the permit and the deny it would expose.
To remove both rules, delete the deny first, then the permit.

.. _setup_acl_rules:

Managing rules
--------------

Using the Web UI
~~~~~~~~~~~~~~~~

Open **Firewall -> Rules** to view and manage rules:

.. image:: images/UI/ACL_Rule_list.png
    :align: center
    :scale: 50%

|

Select **Add IP Rule** to create an IP rule:

.. image:: images/UI/ACL_Rule_Create.png
    :align: center
    :scale: 50%

|

* **Protocol** is chosen by name; **Any (0)** matches every protocol. Choose **Other (enter number)**
  for a protocol the list does not name.
* **Rule Priority**, **Source Address Range** and **Dest Address Range** start empty. The grayed-out
  text is an example, not a value; enter your own.
* **Rule Type: IPsec peer (IKE + ESP, 6 rules)** creates the WAN rules that admit one peer's IPsec
  control plane, as in :ref:`example_acl_rules`: Permit rules for UDP 500, UDP 4500 and ESP, for
  input and output. Enter the priority, the **Peer Address** (the peer's address as seen on the
  wire, as ``/32``, or ``0.0.0.0/0`` for remote-access clients) and **This Gateway's WAN Address**
  (the address configured on the WAN interface; it must be a ``/32``). The six rules are saved together:
  if any of them is refused, none is added.


Use the **MAC/IP Rules** tab to manage rules that also match a source MAC address:

.. image:: images/UI/ACL_MacIP_Rules.png
    :align: center
    :scale: 50%

|

Using the REST API
~~~~~~~~~~~~~~~~~~

Prefer ``PUT`` when replacing a policy or changing related rules together:

* ``PUT /api/acl/v1/rules/ip`` replaces the complete IP rule set.
* ``PUT /api/acl/v1/rules/macip`` replaces the complete MAC/IP rule set.
* Sending an empty list removes all rules of that type, subject to validation.

A replacement includes **every rule of that type**, across LAN and WAN. Keep all
rules you want to retain in the submitted list.

Use ``POST`` to add individual rules and ``DELETE`` to remove them:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``POST /api/acl/v1/rules/ip``
     - Add an IP rule
   * - ``POST /api/acl/v1/rules/macip``
     - Add a MACIP rule
   * - ``DELETE /api/acl/v1/rules/ip``
     - Delete an IP rule
   * - ``DELETE /api/acl/v1/rules/macip``
     - Delete a MACIP rule

.. _view_acl_rules:

Viewing rules through the API
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Retrieve all rules or filter the results by interface role:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/acl/v1/rules/ip``
     - Get the current IP rules
   * - ``GET /api/acl/v1/rules/ip/<interface_role>``
     - Get the current IP rules applied to the WAN or LAN interface
   * - ``GET /api/acl/v1/rules/macip``
     - Get the current MACIP rules
   * - ``GET /api/acl/v1/rules/macip/<interface_role>``
     - Get the current MACIP rules applied to the WAN or LAN interface

.. _acl_concurrent_edits:

Handling concurrent edits
~~~~~~~~~~~~~~~~~~~~~~~~~

A ``PUT`` replaces the whole rule set. If another operator changes it after you
read it, writing your old copy can overwrite their work.

Protect API edits with the version token returned by ``GET``:

#. Read the rule set and its **ETag** response header.
#. Edit your copy and send the ETag as an **If-Match** header with the write.
#. If the gateway returns **HTTP 412**, read the current set and reapply your
   change. The rejected request applies nothing.

Use **If-Match** with ``DELETE`` too. Rules are identified by their matching
fields, excluding priority, so an old copy could otherwise delete a rule that
another operator has reprioritized.

The header is optional. Omit it only when you intend an unconditional write,
such as restoring a saved configuration or creating the first rule set. The Web
UI sends it on every rule edit and reports a conflict if another change wins.

.. _view_acl_stats:

Monitoring and troubleshooting
------------------------------

Open **Firewall -> Sessions & Drops** to view active-session counts, changes in
those counts between samples, and drops. A negative session change means
sessions are closing faster than new sessions are opening. Individual sessions
are not listed.

Additional ACL deny/drop counters are available in **Monitoring -> System
Counters (Errors)**.

.. image:: images/UI/ACL_stats.png
    :align: center
    :scale: 50%

|

When a tunnel fails to establish or carries no traffic, check the ACL deny
counter on **both gateways**. The counter increases on the gateway that dropped
the packet; for IKE, this is usually the responder rather than the initiator.

The :ref:`statistics` API reports ACL deny drops through
``/api/stats/v2/errors``.

.. _example_acl_rules:

Python examples
---------------

The Python ``eshieldq-gateway-client`` library provides ACL methods in
``eshieldq.gateway.client.client_acl``.

Allow all traffic
~~~~~~~~~~~~~~~~~

The ``set_acl_allow_all()`` example permits all traffic in both directions on
LAN and WAN. For an IPsec policy, use the scoped rules described in
:ref:`acl_ipsec_traffic` and the next example.

.. code-block:: python

    from ipaddress import IPv4Network

    from eshieldq.gateway.schemas.intf import IfaceRoleTypes
    from eshieldq.gateway.schemas.acl import AclAction, IpAclRule, IpProtocol, MacIpAclRule

    def set_acl_allow_all(self) -> bool:
        for is_input in [True, False]:
            for role in [IfaceRoleTypes.LAN, IfaceRoleTypes.WAN]:
                rule = IpAclRule(
                    is_permit=AclAction.ACL_ACTION_API_PERMIT,
                    src_prefix=IPv4Network("0.0.0.0/0"),
                    dst_prefix=IPv4Network("0.0.0.0/0"),
                    proto=IpProtocol.IP_API_PROTO_HOPOPT,
                    src_port_first=0,
                    src_port_last=65535,
                    dst_port_first=0,
                    dst_port_last=65535,
                    tcp_flags_mask=0,
                    tcp_flags_value=0,
                    is_input=is_input,
                    priority=0,
                    interface_role=role,
                )
                resp = self.add_acl_rule(rule=rule)
                if not resp.status_code == HTTPStatus.OK:
                    return False
        return True

Permit IPsec establishment traffic on WAN
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

The ``set_acl_wan_allow_ipsec()`` example adds WAN rules for IKE on UDP 500 and
4500, and ESP. It permits traffic addressed to the gateway itself; protected
network traffic needs separate selector rules.

Choose local and remote addresses
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

* **local:** the address configured on this gateway's WAN interface, as a
  ``/32``. In a cloud deployment, use the private interface address rather than
  the public address translated to it. This is the destination of input rules
  and the source of output rules.
* **remote:** the peer's address as seen on the wire. For site-to-site tunnels,
  use its public or NAT address rather than its private interface address. For
  remote-access clients, use ``0.0.0.0/0``.

Only the gateway-facing UDP port is fixed to 500 or 4500. The peer-facing port
stays open because NAT can translate it. Non-initial IP fragments have no UDP
header and match on addresses and protocol alone, so the port restriction does
not apply to those fragments.

Avoid permits with ``0.0.0.0/0`` at both ends and all UDP ports open: they admit
every UDP packet arriving on the WAN.

Prepare the complete policy
^^^^^^^^^^^^^^^^^^^^^^^^^^^

This example **adds** rules. It does not remove existing broad permits,
including those created by the allow-all example. Start with an empty WAN policy
or replace the complete IP rule set with ``PUT``. A replacement must also include
the LAN rules you intend to keep.

Add the protected-network rules described in :ref:`acl_ipsec_traffic` separately.
Without LAN and WAN selector permits, the tunnel can establish without carrying
traffic. Retain upstream ingress and egress filtering and follow the tunnel
lifecycle precautions in that section.

Packet size and ICMP
^^^^^^^^^^^^^^^^^^^^

The gateway keeps the LAN MTU below the WAN MTU so LAN frames still fit after
encapsulation. It does not adjust encrypted packet size in response to WAN-side
ICMP *fragmentation needed* messages.

If a link beyond the WAN has a smaller MTU than the WAN interface, lower the MTU
on hosts behind the LAN. No ICMP rule is needed for the tunnel itself.

For ICMP rules, the API interprets the source port range as the message **type**
and the destination range as the **code**. For example,
``src_port 3-3, dst_port 4-4`` matches *fragmentation needed*.

Example code
^^^^^^^^^^^^

.. code-block:: python

    from ipaddress import IPv4Network

    from eshieldq.gateway.schemas.intf import IfaceRoleTypes
    from eshieldq.gateway.schemas.acl import AclAction, IpAclRule, IpProtocol, MacIpAclRule

    def set_acl_wan_allow_ipsec(self, local: IPv4Network, remote: IPv4Network):
        # local  = IPv4Network("LOCAL_WAN_IP/32")   this gateway's WAN address
        # remote = IPv4Network("PEER_WAN_IP/32")    site-to-site peer, or
        #          IPv4Network("0.0.0.0/0")         remote-access clients
        any_port = dict(src_port_first=0, src_port_last=65535, dst_port_first=0, dst_port_last=65535)
        for is_input in [True, False]:
            src, dst = (remote, local) if is_input else (local, remote)
            for ike_port in [500, 4500]:
                # pin only the gateway-facing port; the peer's port may be NAT-translated.
                # 500 and 4500 are the defaults: a connection configured with another
                # local IKE port needs that port in the list above as well.
                ports = (
                    dict(src_port_first=0, src_port_last=65535, dst_port_first=ike_port, dst_port_last=ike_port)
                    if is_input
                    else dict(src_port_first=ike_port, src_port_last=ike_port, dst_port_first=0, dst_port_last=65535)
                )
                self.add_acl_rule(
                    rule=IpAclRule(
                        is_permit=AclAction.ACL_ACTION_API_PERMIT,
                        src_prefix=src,
                        dst_prefix=dst,
                        proto=IpProtocol.IP_API_PROTO_UDP,
                        tcp_flags_mask=0,
                        tcp_flags_value=0,
                        priority=100,  # ensure this is higher priority than other deny rules
                        is_input=is_input,
                        interface_role=IfaceRoleTypes.WAN,
                        **ports,
                    )
                )
            # ESP carries no ports: the lookup sees port 0 on both sides, so the
            # configured ranges must INCLUDE 0 (0-65535 here) or the rule never matches.
            self.add_acl_rule(
                rule=IpAclRule(
                    is_permit=AclAction.ACL_ACTION_API_PERMIT,
                    src_prefix=src,
                    dst_prefix=dst,
                    proto=IpProtocol.IP_API_PROTO_ESP,
                    tcp_flags_mask=0,
                    tcp_flags_value=0,
                    priority=100,
                    is_input=is_input,
                    interface_role=IfaceRoleTypes.WAN,
                    **any_port,
                )
            )

Next steps
----------

Use :ref:`ipsec_setup` to configure the connections. Permit their IKE and ESP
traffic first, then add protected-network selector permits only after confirming
the tunnel is established, following :ref:`acl_ipsec_traffic`.
