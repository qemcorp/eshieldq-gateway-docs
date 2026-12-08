.. _eula:

End User License Agreement
==========================

**eShield-Q Gateway End User License Agreement**

This End User License Agreement (the "**Agreement**") is between Quantum eMotion
Corp. ("**Quantum eMotion**", "**we**", "**us**") and the person or organization
that deploys, installs or uses the Software ("**you**"). If you accept this
Agreement on behalf of an organization, you confirm that you are authorized to
bind it, and "you" means that organization.

By deploying, installing, enrolling or using the Software you accept this
Agreement. If you do not accept it, do not deploy, install or use the Software.

The Software is for business use only. By accepting this Agreement you confirm
that you are acquiring the Software for the purposes of a business, and not as a
consumer.

Where you and Quantum eMotion have signed a separate agreement that expressly
refers to the Software and states that it replaces this Agreement, signed for
Quantum eMotion by an authorized officer, that agreement governs to the extent of
any conflict.

1. Definitions
--------------

* "**Software**" means the eShield-Q Gateway virtual appliance image, including
  the Open Source Components in it, and every update to it that we make
  available.
* "**Documentation**" means the eShield-Q Gateway user guide and technical
  documentation for the applicable version, published at
  https://eshieldq-gateway-docs.readthedocs.io/en/latest/, excluding marketing
  materials.
* "**Open Source Components**" means the third-party software included in the
  Software that is licensed under an open source license, as listed on the
  :ref:`License and Copyright <license>` page.
* "**Order**" means your cloud marketplace subscription or private offer, or
  your order with us, for the Software.
* "**Subscription**" means the right to use the Software that you purchased
  under an Order, for the term, number of Instances and features stated in the
  Order.
* "**Instance**" means one virtual machine running the Software, including a
  standby that runs it.
* "**Quantum eMotion Services**" means the licensing Authority, the update
  service, the Quantum eMotion entropy service (QEaaS) and support.

2. License grant
----------------

Subject to this Agreement and payment of the applicable fees, we grant you a
non-exclusive, non-transferable, non-sublicensable and revocable license, during
your Subscription, to deploy and run the Software on the number of Instances and
with the features stated in your Order, solely for your internal business
purposes and in accordance with the Documentation.

Features are enabled by the signed license each Instance receives at
:ref:`enrollment <device_enrollment>`. Your entitlements are the lesser of your
Order and that signed license; a license issued in error grants no additional
rights.

Your employees and contractors may use the Software on your behalf, and you are
responsible for their compliance with this Agreement. Using the Software to
provide managed or hosted services to third parties requires our written
authorization in your Order; you remain responsible for those end customers,
will bind them to terms at least as protective of us as this Agreement, and must
not give them any warranty or commitment on our behalf.

3. Restrictions
---------------

Except as expressly permitted by this Agreement, by applicable law that cannot be
excluded by contract, or by the license of an Open Source Component (see
:ref:`section 4 <eula_open_source>`), you will not:

* copy, modify, translate or create derivative works of the Software, except
  copies reasonably required for backup, disaster recovery or by your cloud
  platform to run your licensed Instances;
* reverse engineer, decompile or disassemble the Software, or attempt to derive
  its source code;
* remove, circumvent or interfere with the Software's licensing, enrollment,
  device identity, secure boot, integrity or update-verification mechanisms;
* run more Instances, or use features, beyond those your Subscription grants;
* rent, lease, lend, sell, sublicense or otherwise provide the Software to a
  third party, except as section 2 permits;
* use the QEaaS credential or the entropy it provides outside the Software's own
  operation, or redistribute or resell that entropy;
* use the Software or the Quantum eMotion Services to build a competing product;
* use automated means (other than the Software's own operation), scraping or
  excessive requests against, or otherwise interfere with, the Quantum eMotion
  Services;
* remove or alter any proprietary, copyright or license notice in the Software;
* publish benchmark results of the Software without our prior written consent;
  or
* use the Software in violation of applicable law, including export control and
  sanctions laws.

.. _eula_open_source:

4. Open source software
-----------------------

The Software includes Open Source Components. Each Open Source Component is
licensed to you under its own license, and the full text of those licenses is on
the :ref:`License and Copyright <license>` page. Sections 2, 3, 10 and 11 apply to
an Open Source Component only to the extent its license permits. Nothing in this
Agreement limits the rights an open source license grants you, and where this
Agreement conflicts with such a license, that license prevails for that Open
Source Component.

In particular, for a component licensed under the GNU Lesser General Public
License, you may modify the work that uses that component for your own use and
reverse engineer it to debug such modifications, and sections 3 and 9 do not
restrict those rights.

**Written offer for source code.** For any version of the Software we
distribute, Quantum eMotion will provide the complete corresponding source code
of the Open Source Components in that version that are licensed under the GNU
General Public License or the GNU Lesser General Public License, including our
modifications to them and the scripts used to control their compilation and
installation. This offer is valid to anyone who receives it, for at least three
years after we last distribute that version of the Software.

To request it, email **support@quantumemotion.com** with:

* the subject line ``Open source request``;
* the **image version** of your Software (shown on the **System -> Maintenance**
  page of the Web UI, and by ``GET /api/sys/v1/version``), which identifies the
  exact source set we send; and
* the **postal address** to deliver it to. A request without a delivery address
  cannot be fulfilled.

We deliver the source on a physical medium customarily used for software
interchange (such as a USB drive) to that address. We may charge no more than
our cost of physically performing the distribution.

5. Ownership
------------

The Software is licensed, not sold. Quantum eMotion and its licensors retain all
right, title and interest in the Software, including all intellectual property
rights. No rights are granted by implication or estoppel other than those
expressly stated in this Agreement.

If you give us suggestions or feedback about the Software, we may use them
without restriction or obligation to you.

6. Confidentiality
------------------

You will keep our non-public information confidential, including pricing,
license files, credentials and non-public security advisories, and use it only
to use the Software under this Agreement.

7. Data the Software exchanges with Quantum eMotion
---------------------------------------------------

To operate, the Software communicates with the Quantum eMotion Services,
including:

* at :ref:`enrollment <device_enrollment>` and re-enrollment, sending the cloud
  platform's attested identity document for the Instance and the device's public
  key, so we can verify the Instance and issue its license;
* to :ref:`check for and download updates <updates>`, presenting its license and
  reporting its software version; and
* to obtain :ref:`quantum entropy <quantum_entropy>`, connecting to QEaaS with
  the credential configured on the gateway.

The Software is not designed to send us the content of the traffic it carries or
its private VPN keys. Other data may reach us if you choose to share it, for
example a diagnostic bundle you send to support.

You consent to our collection, use, storage, transfer (including outside Quebec
and Canada) and disclosure of this information to provide, license, secure,
support and improve the Software, to verify compliance with this Agreement, and
to comply with law, including disclosure to law enforcement where legally
required, as described in our privacy policy at https://www.quantumemotion.com/privacy. We may use aggregated
or de-identified data for any purpose.

8. Updates and Quantum eMotion Services
---------------------------------------

Updates we make available are part of the Software and are governed by this
Agreement unless they come with their own terms. We have no obligation to
provide updates or support except as your Order or a separate support agreement
states.

We may change or discontinue features and Quantum eMotion Services, and
continued licensing or access to those services may require you to install
updates. The Quantum eMotion Services are provided without any availability
commitment unless your Order states one.

9. Term, suspension and termination
-----------------------------------

This Agreement starts when you first deploy, install, enroll or use the Software
and continues until terminated. Your license under section 2 lasts only for the
term of your Subscription, and ends when it does.

We may suspend your license or the Quantum eMotion Services, or terminate this
Agreement, immediately on notice if you breach section 2, 3 or 12, fail to pay,
or your use creates a security or legal risk to us or others. For any other
material breach, we may terminate on notice if you do not cure the breach within
thirty (30) days of that notice.

If your Subscription ends or your license is suspended or revoked, Instances may
lose features, updates or access to the Quantum eMotion Services, or stop
processing traffic, and we are not liable for that result. When this Agreement
ends you must stop using the Software and delete every Instance.

Section 4 (as to your rights under open source licenses and our written offer),
sections 5, 6, 7, 10, 11, 12, 13 and 14, accrued payment obligations, and any
other provision that by its nature should survive, survive termination.

10. Disclaimer of warranties
----------------------------

TO THE MAXIMUM EXTENT PERMITTED BY LAW, THE SOFTWARE AND THE QUANTUM EMOTION
SERVICES ARE PROVIDED "AS IS", WITHOUT ANY WARRANTY OR CONDITION OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING, WITHOUT LIMITATION, ANY WARRANTY OR CONDITION OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, TITLE OR NON-INFRINGEMENT, OR
THAT THE SOFTWARE OR THE QUANTUM EMOTION SERVICES WILL BE UNINTERRUPTED OR
ERROR-FREE. IF ANY IMPLIED WARRANTY OR CONDITION CANNOT BE DISCLAIMED IN A
JURISDICTION, ITS DURATION IS LIMITED TO NINETY (90) DAYS FROM THE START OF YOUR
INITIAL SUBSCRIPTION TERM. THE ENTIRE RISK AS TO THE QUALITY, SELECTION AND
PERFORMANCE OF THE SOFTWARE IS WITH YOU.

YOU ACKNOWLEDGE AND AGREE THAT NO VENDOR CAN ASSURE COMPLETE SECURITY, AND THAT
NOTHING IN THIS AGREEMENT OR ELSEWHERE IS A SECURITY GUARANTEE OR ASSURANCE. You
are solely responsible for your security configuration, policies, credentials and
backups, and for deciding whether the Software suits your needs. Quantum eMotion
disclaims liability regarding the cloud platform, web browser or any third-party
device, product or service used to operate the Software.

Open Source Components are provided under their own licenses and without
warranty from Quantum eMotion.

The Software is not designed for use in systems where its failure could lead to
death, personal injury or severe physical or environmental damage.

11. Limitation of liability
---------------------------

TO THE MAXIMUM EXTENT PERMITTED BY LAW, QUANTUM EMOTION AND ITS LICENSORS WILL
NOT BE LIABLE FOR ANY INDIRECT, INCIDENTAL, SPECIAL, CONSEQUENTIAL OR PUNITIVE
DAMAGES; FOR LOST PROFITS, REVENUE, DATA OR BUSINESS; OR FOR ANY SECURITY BREACH,
UNAUTHORIZED ACCESS, LOSS OR CORRUPTION OF DATA, BUSINESS INTERRUPTION, NETWORK
DOWNTIME OR COST OF SUBSTITUTE PRODUCTS, ARISING OUT OF OR RELATING TO THIS
AGREEMENT, THE SOFTWARE OR ANY QUANTUM EMOTION SERVICE, WHETHER IN CONTRACT,
EXTRA-CONTRACTUAL LIABILITY, TORT (INCLUDING NEGLIGENCE) OR OTHERWISE, EVEN IF
ADVISED OF THEIR POSSIBILITY.

OUR TOTAL LIABILITY ARISING OUT OF OR RELATING TO THIS AGREEMENT, THE SOFTWARE OR
ANY QUANTUM EMOTION SERVICE IS LIMITED TO THE FEES PAID FOR THE SUBSCRIPTION
GIVING RISE TO THE CLAIM DURING THE TWELVE (12) MONTHS BEFORE THE EVENT GIVING
RISE TO IT, WHETHER PAID TO US OR TO A MARKETPLACE OPERATOR.

These limits do not apply to liability that cannot be limited by law.

12. Export and government use
-----------------------------

The Software contains cryptography and is subject to the export control and
sanctions laws of Canada, the United States and other countries. You will comply
with those laws and will not export, re-export or provide access to the Software
in violation of them.

The Software is "commercial computer software" and the Documentation is
"commercial computer software documentation". A government end user acquires
them only with the rights set out in this Agreement.

13. Cloud marketplaces
----------------------

If you obtain the Software through a cloud marketplace, the marketplace operator
handles billing under its own terms and is not a party to this Agreement. As
between you and Quantum eMotion, this Agreement governs your use of the Software,
except that if your marketplace offer incorporates a standard marketplace
contract or a negotiated private-offer agreement, that contract governs in place
of this Agreement; section 4 and the licenses of the Open Source Components
always apply.

Software obtained other than from us, from a marketplace listing we publish, or
from an authorized reseller is not eligible for support or updates.

14. General
-----------

* **Governing law.** This Agreement is governed by the laws of the Province of
  Quebec and the federal laws of Canada applicable in it, without regard to
  conflict-of-laws rules. The United Nations Convention on Contracts for the
  International Sale of Goods does not apply. The courts of the judicial
  district of Montreal, Quebec have exclusive jurisdiction, except that Quantum
  eMotion may seek injunctive or other equitable relief, or collect fees, in any
  court of competent jurisdiction.
* **Language.** The parties have required that this Agreement and related
  documents be drawn up in English. *Les parties ont exigé que la présente
  convention et les documents connexes soient rédigés en anglais.*
* **Assignment.** You may not assign this Agreement without our prior written
  consent. We may assign it to an affiliate or a successor to our business.
* **Entire agreement.** This Agreement and your Order are the entire agreement
  between the parties about the Software and supersede any prior understanding.
  Terms in your purchase order or other documents do not apply.
* **Amendments.** This Agreement may be amended only in a writing signed by both
  parties, for Quantum eMotion by an authorized officer. We may publish a new
  version of this Agreement, which applies to updates and Subscription renewals
  after its publication.
* **Force majeure.** Neither party is liable for a failure or delay caused by
  events beyond its reasonable control, including outages of cloud platforms,
  networks or third-party services, except for payment obligations.
* **Severability and waiver.** If a provision is held unenforceable, the rest
  remains in effect. A failure to enforce a provision is not a waiver.
* **Notices.** Notices to Quantum eMotion go to support@quantumemotion.com.

Questions about this Agreement can be sent to support@quantumemotion.com.
