.. _acl_setup:


ACL Setup
=========

eShield-Q Gateway supports Access Control Lists (ACLs) for the Data plane. 
ACL rules are configured to deny or permit traffic based on various packet fields.
The default ACL is configured to deny all traffic.

.. _acl_scope:

What the firewall filters
-------------------------

IP ACL rules attach to the **LAN** and **WAN** traffic interfaces, in each direction
(MAC/IP rules are **ingress-only**: they match packets arriving on the interface and have
no direction setting). They govern three kinds of traffic:

* Traffic addressed to the gateway itself on those interfaces -- most importantly the
  IKE (UDP 500 / 4500) and ESP packets that establish and carry IPsec tunnels. With no
  WAN rule permitting IKE, a peer's tunnel does not establish.
* Traffic forwarded **through** an IPsec tunnel -- packets arriving on the LAN that
  match a tunnel's traffic selector, and the decrypted packets leaving towards the LAN.

* Cleartext traffic arriving on the **WAN** that is not IKE or ESP. The IPsec policy does
  not drop such packets on ingress; whether they are forwarded towards the LAN is decided by
  the WAN-input and LAN-output ACL rules and the routing table. Keep the WAN-input permits to
  IKE and ESP from your peers plus the protected-network selector permit described below (the
  decrypted tunnel payload needs it), and restrict WAN ingress upstream so that a cleartext
  packet matching that selector never reaches the gateway.

The two directions are not symmetric. While an IPsec policy is installed, the gateway does
**not** forward cleartext traffic from the LAN to the WAN: traffic that matches no IPsec policy
is dropped on WAN egress regardless of the ACL, so a permit cannot open an internet breakout. The
IPsec policy makes one exception for its own control plane -- UDP with port 500 or 4500 at both
ends, and the ESP and AH protocols, bypass it from any address -- so a LAN host emitting such
packets would leave in clear through a WAN-output selector permit. Add WAN-output **deny** rules
from the local networks, at a higher priority than the selector permit, for exactly those shapes:
UDP 500 to 500, UDP 4500 to 4500, ESP and AH (exact ports, not a 500-4500 range, which would also
deny legitimate application traffic before encryption).
That guarantee is the IPsec policy's, not the ACL's -- before the first connection is configured
the WAN egress relies on the ACL alone. So add the WAN selector rules only once the tunnel
**reports established** (**VPN -> Active Sessions** shows the IKE SA *ESTABLISHED* with the child SA
installed; activating a connection only starts the negotiation), keep them scoped to the traffic
selectors, and **remove the selector permits -- both WAN directions and the matching LAN rules --
before deactivating or deleting the last tunnel**: ACL rules persist across reboots while a
deactivated connection is not reloaded, so after a restart the permits would be back with no IPsec
policy behind them, and the WAN-input permit would then admit a matching cleartext packet towards
the LAN. The same window exists briefly after every reboot, between the ACL being restored and the
tunnel re-establishing -- and it is not necessarily brief: if the peer is unreachable or
authentication fails, the tunnel never comes back while the permit stays in force. For that reason
a **static WAN-output selector permit must be backed by egress filtering outside the gateway**:
the cloud rules or an upstream firewall pass only IKE and ESP to the peer on WAN egress, so that a
cleartext packet for the protected networks has nowhere to go. On the WAN-to-LAN direction
the ACL is the control, which is why the WAN-input rules should be as narrow as the peers allow.
The Management Interface is outside the ACL entirely (see :ref:`the Management Interface note <acl_mgmt_note>`).

Because the default is deny-all, a newly deployed gateway passes no traffic until rules are
added. A tunnel needs, on the WAN, a permit for IKE (UDP 500 and 4500) and for ESP in both
directions, with the gateway's **own WAN address** as the local end of every rule so that
nothing addressed to the LAN is admitted by them, plus rules for the protected networks on the
LAN **and** on the WAN (the WAN lists see the protected traffic before encryption and after
decryption). For a **site-to-site** tunnel restrict the remote end to the peer gateway's address;
for **remote-access (dial-up)** clients the remote end must stay open (``0.0.0.0/0``, any
source port) because clients connect from changing addresses and from behind NAT. See
:ref:`example_acl_rules`. Rules persist across reboots and software updates.

.. _acl_stateful:

Stateful rules (Permit-Reflect)
-------------------------------

Each IP ACL rule's action is **Deny**, **Permit** or **Permit-Reflect**. MAC/IP rules are
stateless: they deny or permit the packets arriving on the interface and create no session, so
Permit-Reflect applies to IP ACL rules only.

* **Permit** is stateless: it admits packets in the direction the rule is attached to, and
  nothing else. The reply traffic of a permitted TCP or UDP flow arrives in the *opposite*
  direction and needs its own permit rule, or it is dropped.
* **Permit-Reflect** is stateful: the first packet of a permitted flow creates a session, and
  the reply packets of that flow are admitted automatically in the opposite direction while
  the session lives. A connection attempted from the other side does **not** match the
  session and is refused unless a rule permits it. Use Permit-Reflect for client/server
  traffic where only one side may initiate.

Session activity (the active-session count and its change from one sample to the next, which
is negative while sessions close faster than they open) and drops are charted on the Web UI
**Firewall -> Sessions & Drops** page; individual sessions are not listed.

.. _acl_ordering:

Rule ordering
-------------

When more than one rule matches a packet, the rule with the **highest priority value** wins,
so a deny with priority 900 overrides a permit with priority 500 for the same traffic, and the
same deny at priority 100 is shadowed by that permit. Leave gaps between priorities so rules
can be inserted later. To change a rule's priority safely, replace the whole ruleset with
``PUT /api/acl/v1/rules/ip`` carrying the new priorities: it is one request, so there is no
moment at which a deny has been removed and its permit is winning. The Web UI **Edit** action
and a REST delete-then-add both remove the rule first and add it back with the new priority
(equality of two rules ignores the priority, so the delete matches the existing rule); that
leaves a window in which the shadowed rule wins, and a failed add leaves the rule missing.
Prefer the ``PUT`` for a deny that protects something.

If a tunnel does not establish or forwarded traffic does not arrive, check the ACL deny
counter on **Firewall -> Sessions & Drops** (or ``ACL deny packets`` in
**Monitoring -> System Counters**) on **both** gateways: the counter moves on the gateway that
dropped the packet, which for IKE is usually the responder rather than the initiator.

.. _acl_concurrent_edits:

Two operators editing at once
-----------------------------

``PUT /api/acl/v1/rules/ip`` replaces the **whole** rule set, so changing one rule means
reading the set, editing it and writing it back. If someone else changes a rule between
your read and your write, your write would otherwise put the old set back and quietly undo
their change.

Every ``GET`` of the rule set returns an **ETag**, a short token naming the version you
read. Send it back on the write as an ``If-Match`` header and the gateway refuses the write
with **HTTP 412** if the set has changed since -- nothing is applied, and the response says
so. Read the set again and re-apply your change to the current one.

The same applies to ``DELETE``: a rule is identified by what it matches, not by its
priority, so a delete built from an old view can remove a rule someone else has since
re-prioritised. Send the ``ETag`` there too.

The header is optional. Omit it for an unconditional replace -- restoring a saved
configuration, or writing the first rule set on a new gateway -- and the write is applied
whatever the current set is. The web interface sends it on every rule edit, so an edit made
while another operator was changing the same list reports the conflict instead of silently
winning.

.. _acl_refused:

Rules the gateway refuses
-------------------------

A rule is checked as a whole before it is stored, in the Web UI form and at the REST API alike,
and a rule that would filter differently from how it reads is refused (HTTP 422 with the reason):

- **Port ranges must be ordered**: *First* may not exceed *Last* on either side.
- **Port ranges match TCP and UDP only.** For ICMP and ICMPv6 the two ranges match the message
  *type* (source range) and *code* (destination range), which are 0-255. For every other
  protocol -- ESP, AH, GRE, and protocol 0 (*any*) -- the packet carries no ports the filter can
  see, so both ranges must stay at ``0-0`` or ``0-65535``. A narrowed range on such a protocol
  would either never match or match everything.
- **TCP Mask and TCP Value apply to TCP (protocol 6) only**, and the value may only set bits
  the mask compares; leave both at 0 for any other protocol.
- **Interface Role is WAN or LAN.** The Management Interface has no packet filter (see
  :ref:`the Management Interface note <acl_mgmt_note>`).

A rule stored by an earlier release that does not meet these checks is still listed and still
loaded at boot. To remove one, delete it from the table or replace the whole ruleset with
``PUT /api/acl/v1/rules/ip``.

.. _acl_self_lockout:

A second check protects the tunnels themselves. A WAN-input **Deny** with source ``0.0.0.0/0``
that covers IKE or ESP addressed to the gateway -- protocol *any*, UDP with a destination port
range covering a configured connection's IKE port (500 and 4500 unless the connection sets
another local port), ESP (protocol 50) or AH (protocol 51) -- cuts the control plane that
establishes and re-establishes every tunnel, and on a remote gateway it usually cuts the
management path that would be used to undo it. So the resulting WAN-input list is evaluated
the way the packet filter will apply it (highest priority first, first match wins) for each
configured connection: if such a deny is what a peer's IKE or ESP would hit, the request is
refused with **HTTP 409** naming the rule, the traffic it cuts and the connections it would
strand. A ``PUT`` that contains such a rule is refused as a whole, and nothing in it is applied.
With no connection configured yet, the same deny is still refused unless a higher-priority
permit for IKE and ESP shadows it, because it would strand the first tunnel configured later.

What is **not** refused: a deny whose source is narrower than ``0.0.0.0/0`` (denying one peer is
policy), a wildcard deny that a higher-priority **Permit** or **Permit-Reflect** for the peer's
IKE and ESP shadows (the default-deny pattern in :ref:`acl_ordering`; for remote-access or
FQDN peers that permit must itself have source ``0.0.0.0/0``), a deny whose destination does
not cover the gateway's own WAN address, and a rule list that simply lacks an IKE permit -- the
gateway starts in that state, and it is covered by :ref:`acl_scope`, not by this check.

To keep the deny, give it the peer's address as the source prefix, or add the permits for the
peer's IKE (UDP 500 and 4500) and ESP at a higher priority and send both in one ``PUT``.

**Deleting** a rule is checked the same way, and for the same reason: a wildcard deny that is
acceptable only because a higher-priority permit shadows it becomes the lockout above the moment
that permit is removed. A ``DELETE`` whose resulting list would cut a peer's IKE or ESP is
refused with **HTTP 409**, naming both the rule being deleted and the deny its removal would
expose; the rule stays. Delete the deny first, then the permit. Editing a rule in the web
interface sends the whole list as one ``PUT`` for this reason -- a delete followed by an add
would apply each half on its own, and a refused second half would leave the rule gone.


There are two types of ACLs:
MACIP ACLs - rules based on MAC or IP address - performance is better than IP ACLs
IP ACLs - rules based on IP address and other Layer3 and Layer4 network fields

ACL rules follow a priority ordering where ACLs with the highest priority are applied first (see :ref:`acl_ordering`). 
ACL Rules are applied to a specific interface role. LAN or WAN are the currently supported interface roles.

.. _acl_mgmt_note:

.. note::
    The Management Interface is not affected by the configuration of the ACLs. 
    Management Interface firewalling is performed by the management software for the eShield-Q Gateway.


.. _setup_acl_rules:

Setup ACL Rules
---------------

The eShield-Q Gateway allows ACL rules to be created and managed using the Web UI and REST API.

The Web UI **Firewall -> Rules** page is used to configure ACL rules:

.. image:: images/UI/ACL_Rule_list.png
    :align: center
    :scale: 50%
    
|

Adding a new rule is done by selecting the "Add Rule" button on the top of the Web UI:

.. image:: images/UI/ACL_Rule_Create.png
    :align: center
    :scale: 50%

|

MAC/IP ACL rules (matching on source MAC address in addition to IP) are managed
on the same page under the **MAC/IP Rules** tab:

.. image:: images/UI/ACL_MacIP_Rules.png
    :align: center
    :scale: 50%

|

-------
ACL API
-------
The REST API provides two methods to configure ACL rules:
The recommended way is to replace the entire set of rules using the "PUT" method.

* Set the current IP ACL Rules: PUT ``/api/acl/v1/rules/ip``
* Set the current MACIP ACL Rules: PUT ``/api/acl/v1/rules/macip``
* PUT an empty list to delete all current ACL rules

Alternatively the "POST" method can be used to add new rules which are applied based on the ACL priorities.
It is recommended when adding rules to leave gaps in the priority ordering to allow for future rule expansion.

* Add an IP Rule: POST ``/api/acl/v1/rules/ip``
* Add a MACIP Rule: POST ``/api/acl/v1/rules/macip``
* Delete an ACL Rule: DELETE ``/api/acl/v1/rules/ip``
* Delete a MACIP Rule: DELETE ``/api/acl/v1/rules/macip``

.. _view_acl_rules:

View ACL Rules
--------------

The eShield-Q Gateway allows ACL rules to be viewed using the REST API:

* Get the current IP Rules: GET ``/api/acl/v1/rules/ip``
* Get the current IP Rules applied to the WAN or LAN interface: GET ``/api/acl/v1/rules/ip/<interface_role>``
* Get the current MACIP Rules: GET ``/api/acl/v1/rules/macip``
* Get the current MACIP Rules applied to the WAN or LAN interface: GET ``/api/acl/v1/rules/macip/<interface_role>``

.. _view_acl_stats:

View ACL Stats
--------------

The Web UI **Firewall -> Sessions & Drops** page is used to view ACL statistics.
Additional ACL drop/deny counters are available in Monitoring -> System Counters (Errors).

.. image:: images/UI/ACL_stats.png
    :align: center
    :scale: 50%

|

.. note::
    The REST API provides statistics on ACL rule violations (deny drops) reported in the ``/api/stats/v2/errors`` statistics see :ref:`statistics`


.. _example_acl_rules:

Example ACL Rules
-----------------
REST API methods are provided in the python eshieldq-gateway-client library ``eshieldq.gateway.client.client_acl``

Example: ACL rule to allow all traffic on both WAN and LAN interfaces - from ``eshieldq.gateway.client.client_acl.set_acl_allow_all()``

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


Example: WAN rules that admit the IPsec control plane -- IKE on UDP 500 and 4500 and ESP --
addressed to this gateway's own WAN address. The protected networks'
own WAN and LAN rules (see :ref:`acl_scope`) are added separately, scoped to the traffic
selectors. ``local`` is the address **configured on the
gateway's WAN interface**, as a ``/32``; in a cloud deployment that is the private interface
address, not the public address the provider translates to it. It is the destination of every
input rule and the source of every output rule, so the rules can never admit a packet routed
towards the LAN. ``remote`` is the peer's address **as seen on the wire** -- its public or
NAT address, not its private interface address -- for a site-to-site tunnel, or ``0.0.0.0/0``
for remote-access clients. Only the gateway-facing port is pinned to 500 or 4500; the
peer-facing port stays open because a NAT in front of the peer may translate it. (Non-initial
IP fragments carry no UDP header and are matched on addresses and protocol only, so the port
pin is not absolute for fragmented UDP.) A rule with ``0.0.0.0/0`` at both ends and all UDP
ports open would admit every UDP packet arriving on the WAN (see :ref:`acl_scope`).

The gateway does not adjust the encrypted packet size in response to WAN-side ICMP
*fragmentation needed* messages; it keeps the LAN MTU below the WAN MTU so that every frame that
fits the LAN still fits the WAN link once encapsulated. If a link beyond the WAN has a smaller MTU
than the WAN interface, lower the MTU on the hosts behind the LAN. No ICMP rule is needed for the
tunnel itself. (For ICMP rules in general, the API reads the source port range as the ICMP
**type** and the destination port range as the **code**, so ``src_port 3-3, dst_port 4-4``
matches exactly *fragmentation needed*.)

The rules above admit the tunnel's *control plane*. The **protected traffic itself** also crosses
the WAN lists: a packet from the local network is checked by the WAN **output** ACL before it is
encrypted, and the decrypted packet from the peer by the WAN **input** ACL, so the two lists must
also permit the traffic selectors -- local network to remote network on output, remote network to
local network on input -- together with the matching LAN input and output rules. Without them the
tunnel establishes and carries nothing, and the deny counter shows why. Note that the WAN-input
selector permit cannot tell a decrypted packet from a cleartext packet with the same addresses
arriving on the WAN: if the cloud rules or an upstream firewall let such a packet reach the
gateway, this rule admits it too. Restrict WAN ingress upstream to IKE and ESP from your peers.

This recipe **adds** rules; it does not remove a broader permit that is already in the table,
such as the allow-all example above. Start from an empty WAN policy, or use ``PUT`` to replace
the whole ruleset -- and remember that the ``PUT`` replaces **every** IP ACL rule, LAN included,
so the list you send must also carry the LAN rules for the protected networks or the tunnel will
establish and carry nothing:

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


Next Steps
-----------
Once the eShield-Q Gateway is configured to allow the desired traffic on both LAN and WAN interfaces, 
IPsec connections may be configured see :ref:`ipsec_setup`