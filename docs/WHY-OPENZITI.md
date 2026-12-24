# Why Use OpenZiti?

*A clear, approachable guide to Zero Trust networking — no cybersecurity degree required.*

> [!TIP]
> **Presenting this to a team?** Launch the live **[Browser Slide Show](https://moscait.github.io/baked-pasta/docs/why-openziti-slides.html)** (or open [`docs/why-openziti-slides.html`](why-openziti-slides.html) locally offline). Supports keyboard arrows, fullscreen `F`, slide grid `G`, speaker notes `N`, and light/dark mode `T`.

---

## The 30-Second Version

Most companies protect their software like a **medieval castle**: they build a wall around the network, leave a few front doors open (websites, VPNs, remote logins), and trust everyone who makes it inside.

The problem? **Anyone on the internet can walk up to those doors 24 hours a day and try to break in** — and if one employee's password or laptop is compromised, the intruder can wander freely inside the castle unless you build and maintain extra layers of internal walls.

**OpenZiti** flips the model completely:

1. **No open doors on your apps or servers** — Your apps and databases become **"dark"** (invisible to scanners and attackers), because they only make *outbound* connections to a hardened OpenZiti rendezvous point.
2. **Prove who you are *before* connecting** — Every person, device, and service is verified cryptographically before a single byte reaches your app.
3. **Built-in least privilege** — Like a hotel keycard that opens *your* room, never a master key to the whole building — without bolting on extra internal firewall systems.
4. **Works anywhere, with no VPN headaches** — Always-on and seamless across home Wi-Fi, coffee shops, offices, and clouds.
5. **Not just for people** — Remote access is where most teams start, but the same model covers services, automation, and machines.

---

## 1. The Old Castle vs. OpenZiti Zero Trust

Traditional networks were designed decades ago when everyone sat in the same office building and all software lived in a basement server room. Today, people work from everywhere and apps live across multiple clouds.

Putting a VPN in front of a traditional network only moves the front door — it still leaves a public doorway for bots to hammer, and once someone is inside the VPN, they get broad network access unless you bolt on and maintain extra micro-segmentation layers (VLANs, internal firewalls, or separate policy tools).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../assets/diagrams/why-castle-vs-zero-trust-on-dark.svg">
  <img src="../assets/diagrams/why-castle-vs-zero-trust.svg" alt="Side-by-side comparison of Traditional Castle-and-Moat Network vs. OpenZiti Zero Trust" width="100%">
</picture>

**In plain terms:** Instead of trusting *where* someone is sitting ("you're in the office" or "you're on the VPN"), OpenZiti trusts **verified identity and explicit permission** for every single application.

---

## 2. Invisible ("Dark") Services: You Can't Attack What You Can't Find

Every minute of every day, automated bots scan the entire public internet looking for open doors (open network ports) and known software flaws. If your server has a public door, bots *will* find it within minutes.

OpenZiti eliminates inbound doors altogether. Your server's firewall blocks **100% of incoming traffic**. Instead, your server makes an **outbound** connection to the OpenZiti network, and authorized users also dial **outbound**. OpenZiti checks identity and permissions first, then stitches a private, end-to-end encrypted tunnel between them.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../assets/diagrams/why-dark-services-on-dark.svg">
  <img src="../assets/diagrams/why-dark-services.svg" alt="How dark services stay invisible using outbound-only connections to the OpenZiti overlay" width="100%">
</picture>

- **No public IP required** for your internal apps or databases.
- **Immune to port scanning and direct DDoS** against your private servers — there is literally nothing listening for attackers to hit.
- **No firewall-rule spaghetti** — IT no longer has to punch temporary holes in firewalls every time a remote worker or partner needs access.

> [!NOTE]
> **Wait — doesn't *something* still need an open port?**
> Yes! Good catch. The **OpenZiti overlay itself** (the meeting point in the middle) has a small, hardened entry point so your devices and servers have somewhere to dial out to — guarded by strict cryptographic identity checks before any traffic is forwarded. What stays **100% dark with zero open inbound ports** are your actual **applications, databases, and private servers**. Think of it like a private club: the club has one heavily guarded front door, so you never have to publish your own home address or leave doors open at your house.

---

## 3. Stopping Lateral Movement: Containing the Blast Radius

Most headline-making data breaches do not happen in one step. An attacker phishes a single employee in Sales, lands on their laptop, and then quietly explores the company network until they find Payroll, Customer Databases, or Production Servers. That roaming is called **lateral movement**.

Can you add **micro-segmentation** on top of a traditional VPN to limit lateral movement? **Yes** — using extra VLANs, internal firewalls, or separate segmentation tools. The catch is that it becomes **one more complex system to buy, configure, and keep in sync** every time an app moves or a team changes.

With OpenZiti, micro-segmentation isn't an add-on — it is built into how connections work from day one. Each person, device, and service only receives private, encrypted paths to the exact apps their role allows. Everything else doesn't just say "Access Denied" — **it does not exist on their network at all**.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../assets/diagrams/why-least-privilege-on-dark.svg">
  <img src="../assets/diagrams/why-least-privilege.svg" alt="Least-privilege micro-segmentation containing a compromised laptop to a single app" width="100%">
</picture>

- **One compromised laptop does not equal a company-wide breach.**
- **Signing in opens nothing by itself:** A VPN rule for a network also covers the next app added to it. In OpenZiti, a new app stays out of reach until a policy covers it.
- **Servers are contained too:** A hacked web server or build runner can only reach the services its own identity is allowed to use.
- **Contractors and partners** can be given temporary access to *one* specific tool without ever touching your internal network.
- **Instant offboarding:** Revoking an identity cuts off access everywhere in seconds.

---

## 4. Works Anywhere — Without the VPN Bottleneck

Ask any remote employee what they hate most about corporate IT, and **"the VPN"** is usually at the top of the list. Traditional VPNs force all traffic to detour through a single central office gateway — even when the employee is at home and the app is in the cloud.

OpenZiti replaces that central bottleneck with an intelligent, always-on overlay mesh.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../assets/diagrams/why-everywhere-no-vpn-on-dark.svg">
  <img src="../assets/diagrams/why-everywhere-no-vpn.svg" alt="Comparison of traditional VPN hairpin bottleneck vs. OpenZiti direct multi-cloud mesh" width="100%">
</picture>

- **Zero "connect to VPN" popups:** It runs quietly in the background. Users just open their apps normally.
- **Quicker to set up and change:** Once the overlay is running, adding an app or a user is a policy change — no new inbound firewall rules, site-to-site tunnels, or IP clashes to untangle.
- **Policies follow roles, not addresses:** When a team grows or an app moves to a new server, the same policies still apply.
- **No forced detour:** Traffic to AWS, Azure, Oracle Cloud, your office, or an edge device doesn't have to pass through a central office gateway. Actual speed depends on where you place your OpenZiti routers.
- **Survives network changes:** Switching from home Wi-Fi to mobile 5G doesn't kick you out of your work.

---

## 5. Beyond Remote Access: Every Connection Gets an Identity

So far, most of the examples have been people reaching apps. That's where most teams start, but nothing in the model says an identity has to belong to a person. The same rules — verified identity, explicit permission, nothing exposed — apply to software and machines:

- **Service to service:** The orders service can reach the payments database. Nothing else can, even from the server next door or another cloud. (Network teams call this *east-west* traffic.)
- **Automation and AI agents:** A build job or AI agent gets its own identity and reaches one internal API, with no shared VPN account or IP allowlist.
- **Factories and devices (OT / IoT):** A vendor services one machine without ever joining the plant network. Most industrial controllers can't run OpenZiti software themselves, so a gateway sits in front of them.
- **Inside the app itself:** With the OpenZiti SDK built in, an application carries its own identity and needs no port open to the network.

> [!NOTE]
> The Baked Pasta sandbox demonstrates the last one: a person reaching an app with OpenZiti embedded in it. The other examples use the same model but aren't part of the sandbox.

The Cloud Security Alliance has published on this approach as [Identity-Defined Reachability](https://cloudsecurityalliance.org/blog/2026/10/30/identity-defined-reachability-reducing-exposure-and-connectivity-friction-in-an-age-of-machine-speed-attack).

---

## 6. Suspend One Supplier, Keep Everyone Else Working

Suppose a supplier with 500 engineers uses 100 of your services, and that supplier is breached. On a shared network, you would be hunting through accounts and firewall rules, or disconnecting services that other people need.

With OpenZiti, every one of those engineers carries the same attribute (a tag such as "Supplier A"), and one policy grants that tag its access. **One policy change suspends the entire supplier in seconds**, while everyone else keeps using the very same services through their own policies:

| Access to the same 100 services | Normal day | During the incident | After the all-clear |
| :--- | :--- | :--- | :--- |
| **Supplier A: 500 engineers** | Allowed | **Suspended** | Restored |
| **Supplier B** | Allowed | Still working | Allowed |
| **Your own employees** | Allowed | Still working | Allowed |
| **Automated systems** | Allowed | Still working | Allowed |

Reversing that one change brings the whole supplier back. When you plan for this, make sure no other policy also grants the supplier access, and test how quickly sessions that are already open end, as well as whether new ones are refused.

---

## 7. Adopt at Your Own Pace — No "Big Bang" Rewrite

A common worry is: *"This sounds great, but do we have to rewrite all our software?"*

**No.** OpenZiti meets you where you are with two complementary approaches:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../assets/diagrams/why-adoption-paths-on-dark.svg">
  <img src="../assets/diagrams/why-adoption-paths.svg" alt="Two adoption paths: Step 1 drop-in tunnelers with zero code changes, Step 2 embedded OpenZiti SDK" width="100%">
</picture>

1. **Step 1 — Start Today (Zero Code Changes):** Drop a lightweight OpenZiti Tunneler next to your existing apps, databases, or servers, and install the OpenZiti Edge app on laptops/phones. You can close public inbound ports and retire legacy VPNs immediately.
2. **Step 2 — Go Further (Embedded in Your App):** For crown-jewel or newly built software, developers can embed the OpenZiti SDK directly inside the application code. The app doesn't even open a local network port — end-to-end encryption runs directly from code to code.

Either way, move **one connection at a time**: migrate it, test it, have a rollback plan, and only then close the old route.

---

## At a Glance: Traditional VPN vs. OpenZiti

| Question | Traditional VPN / Firewall | OpenZiti |
| :--- | :--- | :--- |
| **Can strangers on the internet find your servers?** | Yes — open public ports are scanned 24/7 | **No** — your app servers are outbound-only ("dark"); only the hardened overlay accepts verified connections |
| **What happens if one laptop is compromised?** | By default, the attacker can roam (blocking this requires bolting on & maintaining separate micro-segmentation tools) | **Contained by default** — least-privilege micro-segmentation is built in; other apps don't exist to that device |
| **What is the day-to-day employee experience?** | Manual VPN logins, slow connections, frequent drops | **Invisible** — always-on, works from anywhere |
| **Can it span multiple clouds and offices?** | Complex site-to-site VPNs and overlapping IP headaches | **Effortless** — one unified private overlay across all clouds |
| **Does it cover services, devices, and automation?** | Possible, but access is typically granted by network, not by service | **Yes** — each gets its own identity and per-service permissions |
| **Do we have to rewrite existing apps?** | No | **No** — start with drop-in tunnelers, embed SDKs later |
| **Is it locked to one vendor?** | Often proprietary hardware or per-seat appliances | **100% Open Source** (Apache 2.0), self-hostable anywhere |

---

## What It Means for Every Role

- **For Business Leaders & Executives:** Dramatically shrinks the risk of ransomware and data breaches, simplifies compliance audits (least-privilege access by default), and avoids vendor lock-in because OpenZiti is open source.
- **For Everyday Employees:** No more wrestling with flaky VPN clients or waiting on IT tickets just to work from a hotel, home office, or phone.
- **For IT & Operations:** Eliminates fragile firewall-rule spreadsheets, public IP exposure, and complex multi-cloud VPN peering.
- **For Software Developers:** Lets apps communicate securely across any network without worrying about IP addresses, NAT, firewalls, or TLS certificate plumbing.

---

## Try It Live in 5 Minutes

This repository (**Baked Pasta**) includes a self-contained local sandbox that lets you experience the difference firsthand — comparing a traditional exposed web app side-by-side with an invisible, zero-port OpenZiti app (`zt-app`):

```bash
make sandbox-up
```

See the [README](../README.md) for the quickstart, or launch the live **[Browser Slide Show](https://moscait.github.io/baked-pasta/docs/why-openziti-slides.html)** to walk your team through these concepts in presentation mode.

---

*With thanks to Philip Griffiths, NetFoundry, for contributions from his US DoW Zero Trust practitioner training.*
