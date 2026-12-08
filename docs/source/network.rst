.. _network_setup:

Network Setup
=============
The eShield-Q Gateway supports multiple interfaces Roles: LAN, WAN, and MGMT.
The eShield-Q Gateway allows administrators to assign IP Addresses and Routes to interfaces.
The eShield-Q Gateway supports IPv4 addresses. IPv6 will be supported in the future.

.. _interface_setup:

Interface Address Setup
-----------------------

The Web UI Network page is used to manage Interface Addresses.

.. image:: images/UI/Network_Interfaces.png
    :align: center

|

--------------------------
Modify Interface Addresses
--------------------------

Add or modify existing Network Interface Addresses on the Web UI **Network -> Interfaces** page.
Select the WAN or LAN interface to modify and click on the **Actions Menu -> Edit Interface Settings**.

.. image:: images/UI/Network_Change_Interface.png
    :align: center
    :scale: 50%

|

.. _route_setup:

Route Setup
-----------
Routes are used to forward packets from one interface to another.
The eShield-Q Gateway allows administrators to manage system routes for the LAN and WAN interfaces.

Using the Web UI, **Network -> Routing** page is used to manage Routes.

.. image:: images/UI/Network_Routes.png
    :align: center

|

A route sends traffic for an **IP Subnet** via a **Gateway IP Address**, an
**Interface** (WAN or LAN), or both. IPv4 and IPv6 routes are supported; the gateway
must be the same IP version as the subnet.

.. _route_add:

-----------
Add a route
-----------

#. Go to **Network -> Routing** and click **Add IP Route**.
#. Enter the **IP Subnet** (for example ``198.51.100.0/24``), and a **Gateway IP
   Address**, an **Interface** (WAN or LAN), or both.
#. Click **Add Route**.

REST API: ``POST /api/interfaces/v1/routes`` with a route body.
``interface_role`` is ``wan``, ``lan``, or ``null`` for a route via the gateway
only:

.. code-block:: json

    {
      "ip_subnet": {"subnet": "198.51.100.0/24"},
      "gateway_ip": {"ip": "203.0.113.1"},
      "interface_role": "wan"
    }

.. _route_edit:

------------
Edit a route
------------

Editing changes a saved route in place. The new route is in effect before the
old one is removed, so traffic for the subnet keeps flowing during the change,
and if the change is refused the original route stays in effect.

#. Go to **Network -> Routing**.
#. In the saved route's row, open the **Actions** menu and select **Edit IP
   Route**. The dialog opens with the route's current values.
#. Change the **IP Subnet**, **Gateway IP Address** or **Interface**.
#. Click **Save Route**.

.. image:: images/UI/Network_Route_Edit.png
    :scale: 50%
    :align: center

|

REST API: ``PUT /api/interfaces/v1/routes`` with the saved route as
``current`` (exactly as ``GET /api/interfaces/v1/routes`` lists it)
and the replacement as ``new``:

.. code-block:: json

    {
      "current": {
        "ip_subnet": {"subnet": "198.51.100.0/24"},
        "gateway_ip": {"ip": "203.0.113.1"},
        "interface_role": "wan"
      },
      "new": {
        "ip_subnet": {"subnet": "198.51.100.0/24"},
        "gateway_ip": {"ip": "203.0.113.2"},
        "interface_role": "wan"
      }
    }

A successful edit returns ``200`` and the saved route.

**Verify:** the route list shows the new values, and the **Forwarding Table**
on the same page
(see :ref:`fib_table`) shows the subnet via the new gateway or interface.

**If it fails:** see :ref:`troubleshooting_routes`.

.. _route_delete:

--------------
Delete a route
--------------

#. Go to **Network -> Routing**.
#. In the saved route's row, open the **Actions** menu, select **Delete IP
   Route**, and confirm.

REST API: ``DELETE /api/interfaces/v1/routes`` with the route body, as for
adding.

.. _interface_role_assignment:


Interface Role Assignment
-------------------------
The eShield-Q Gateway supports multiple interfaces Roles: LAN, WAN, and MGMT.
The first network interface is MGMT, as is the interface that carries the gateway's preferred IPv4
default route (normally the same one); MGMT never takes a WAN or LAN role.
At first boot the eShield-Q Gateway gives WAN to the first remaining interface and LAN to the second,
in the cloud's own interface order (the AWS network card and device index, the network interface
order on a Google Cloud VM), or in PCI order where there is no cloud interface order to read (a
hypervisor or bare metal, or a cloud whose metadata service does not answer at first boot).
Azure does not list a VM's NICs in the order they are attached, so on Azure the gateway gives WAN
and LAN to the NICs named by the VM tags ``sk_wan_ip`` and ``sk_lan_ip``, each the private IPv4
address of that NIC (see :ref:`azure_role_tags`).
Otherwise the interfaces' IP addresses never decide a role, so any address ranges work,
and the choice is saved and kept on every later boot.

.. _interface_role_first_login:

**When the gateway cannot choose.** If fewer than two interfaces remain besides MGMT, the cloud's
metadata service does not answer and more than two remain, on Azure the two tags are missing or do
not name two of the VM's other NICs, or a saved WAN or LAN interface is no longer attached, the
gateway assigns no roles, the data plane does not start and VPN traffic is stopped. The reason is
printed on the serial console, for example::

    vpp: ERROR: cloud metadata unavailable and 3 candidate NICs for 2 role(s) (eth1 eth2 eth3); not guessing. Nothing moved, nothing saved. Choose WAN and LAN in the Web UI (Network -> Interfaces), then reboot.

MGMT stays reachable, and the Web UI asks an administrator to choose:

#. Sign in to the Web UI. A notice on every page says *WAN and LAN interfaces are not assigned; VPN
   traffic is stopped.* (an operator sees the notice but cannot assign).
#. Click **Assign** on the notice, or **Assign Interface Roles** on **Network -> Interfaces**. The
   dialog shows why the gateway could not choose, and lists each interface besides MGMT by its name,
   MAC address and IPv4 addresses.
#. Choose the **WAN Interface** and the **LAN Interface**, and click **Save**. Interface addresses,
   routes, ACL rules and IPsec connections already saved apply to the interfaces you choose; the
   dialog lists them first.
#. The notice changes to *Interface roles saved; reboot to apply.* Click **Reboot** and confirm. The
   gateway applies the roles at that boot and keeps them.

If the gateway lists fewer than two interfaces, nothing can be assigned: attach another network
interface and reboot. Fixing the cause on the serial console (on Azure, adding or correcting the
tags) and rebooting also works; until roles are saved, the gateway chooses again at every boot.

**Changing the roles.** Once the gateway has chosen its roles, the eShield-Q Gateway allows users to
re-assign the role of an interface to be either LAN or WAN, only before any interface address,
route, ACL rule or IPsec connection is saved. A Reboot is required to take effect. On a configured
gateway the change is refused with a list of what is saved; delete those items, then re-assign the
roles.

Using the Web UI, **Network -> Interfaces -> Assign Interface Roles** is used to manage Interface Roles.

.. image:: images/UI/Network_Interface_Assign_Roles.png
    :align: center

|


.. _fib_table:

FIB Table
---------
The eShield-Q Gateway determines how network packets are routed based on multiple decision points including:
the system routes, IPsec connections and filtering rules.
The Forwarding Information Base (FIB) table is used to determine the routing path for a packet.

Direct manipulation of the FIB table is not allowed as it is a combination of routing and security settings.
The FIB is useful to troubleshoot routing problems.

The Web UI **Network -> Routing -> Forwarding Table** shows the current FIB,
IPv4 and IPv6, one row per route:

* **Prefix** -- the destination, with its table when it is not the main table.
* **Next hop** -- the gateway the packet is sent to; empty when the destination
  is on a connected subnet.
* **Interface** -- the interface the packet leaves on.
* **Type** -- *Next hop* (forwarded to the gateway), *Attached* (on the
  interface's connected subnet), *Local* (addressed to the gateway itself),
  *Drop*, *Unreachable* or *Prohibited* (discarded), *Table lookup* (looked up
  again in another table).
* **Source** -- *Static* (a configured route), *Connected* (an interface
  address or subnet), *Neighbor*, *DHCP* or *System*.
* **Saved route** -- *Saved* when the entry comes from a route saved under
  Static Routes. A saved route that is not in the table is listed with *Not in
  table* and a warning above the table; check that its interface still exists.

Entries the gateway installs for itself -- its own addresses, the network and
broadcast addresses of its subnets, resolved neighbors, and the built-in default,
multicast and broadcast entries -- are hidden until you turn on **Show system
entries**. Connected subnets are always shown.

A route with several equal-cost paths lists each further path on its own row
under it. Click a column header to sort, and use the search box to filter by any
column.

.. image:: images/UI/Network_FIB.png
    :align: center

|

.. _network_api:

Network REST API
----------------
The same interface, route, and role operations are available through the REST
API under ``/api/interfaces``. A request names an interface by its role
(``wan``, ``lan`` or ``mgmt``); addresses and routes take ``wan`` or ``lan``:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Request
     - Description
   * - ``GET /api/interfaces/v1/roles``
     - List the WAN, LAN and management interfaces
   * - ``GET /api/interfaces/v1/roles/<interface_role>``
     - Show one role's interface
   * - ``POST /api/interfaces/v1/roles/<interface_role>/ips``
     - Add an IP address to the WAN or LAN interface
   * - ``DELETE /api/interfaces/v1/roles/<interface_role>/ips``
     - Remove an IP address from the WAN or LAN interface
   * - ``GET /api/interfaces/v1/roles/choice``
     - Whether the WAN and LAN interfaces must be assigned because the gateway could not choose
       them at boot (``pending``), why, the interfaces to choose from, and the pair saved since
       (``chosen``), which the next boot applies
   * - ``POST /api/interfaces/v1/roles``
     - Assign interface roles (LAN/WAN), only before any interface address, route, ACL rule or IPsec connection is saved; while a choice is pending, any two of its interfaces, whatever is saved; a reboot is required to take effect
   * - ``GET /api/interfaces/v1/routes``
     - List saved routes
   * - ``POST /api/interfaces/v1/routes``
     - Add a route
   * - ``PUT /api/interfaces/v1/routes``
     - Edit a route (see :ref:`route_edit`)
   * - ``DELETE /api/interfaces/v1/routes``
     - Delete a route
   * - ``GET /api/interfaces/v1/forwarding-table``
     - View the live FIB, one record per route with its prefix, table, source and forwarding paths (next hop, interface, type), IPv4 and IPv6



