# Requirements

What to install before you use Baked Pasta, by operating system:

- [Windows](#windows)
- [Windows with WSL](#windows-with-wsl)
- [macOS](#macos)
- [Linux: Fedora, RHEL and compatible](#linux-fedora-rhel-and-compatible)
- [Linux: Debian, Ubuntu and compatible](#linux-debian-ubuntu-and-compatible)

Then [check your setup](#check-your-setup). Some tasks [need extra tools](#extra-tools-for-some-tasks).

## What everyone needs

| You want to | You need |
| :--- | :--- |
| Run the local sandbox (Configuration 1) | A container engine with Compose, GNU Make, Bash, `curl`, `unzip`, the [hosts entries](#hosts-entries), and free ports 8080, 8443, 1280, 8444 (TCP) and 5300 (UDP) on `127.0.0.1` |
| Open the dark app over OpenZiti | An OpenZiti client, such as Ziti Desktop Edge, on the computer with your browser ([downloads](https://openziti.io/docs/downloads)) |
| Deploy to a Linux host (Configuration 2) | On your computer: Bash, `ssh`, `tar`, `curl` and `unzip`. The installer sets up the host itself; see [supported hosts](infrastructure/README.md#-supported-operating-systems) |

You don't need Java, Maven or Node.js to run the sandbox.

### Container engine

Use either one:

- **Docker** with the Compose plugin (`docker compose`).
- **Podman** with `podman-compose`. You don't need the `podman-docker` package or a `docker` alias.

`make` uses Docker if it is installed and Podman otherwise. To choose, add `CONTAINER_ENGINE=podman` (or `docker`) to the command.

With Podman, start the sandbox with `make sandbox-up`, not with `podman compose up`. By default, Podman copies your hosts file into the containers, which keeps the sandbox from finishing its setup. `make` turns that off using [`scripts/podman/containers.conf`](scripts/podman/containers.conf).

### Hosts entries

Add these lines to the hosts file. The section for your system says which file, and whether you need the second line.

```hosts
127.0.0.1 app.local menu.local ziti-controller.local zt.local
::1       app.local menu.local ziti-controller.local zt.local
```

Don't add `zt-app.local`, `zt-app-local` or the `zt-python-hello-world` names: the OpenZiti client handles them.

## Windows

The Makefile and scripts need Bash and Linux tools, so PowerShell and Command Prompt can't run them. Install WSL, then follow [Windows with WSL](#windows-with-wsl). In PowerShell as administrator:

```powershell
wsl --install
```

This installs Ubuntu by default. `wsl --list --online` shows the other distributions, including Fedora.

## Windows with WSL

You need WSL 2; `wsl --list --verbose` shows the version of each distribution.

**In the Linux distribution:**

1. Follow the [Fedora](#linux-fedora-rhel-and-compatible) or [Debian/Ubuntu](#linux-debian-ubuntu-and-compatible) section, but skip its hosts step.
2. Check that systemd is on: `ps -p 1 -o comm=` should print `systemd`. If it doesn't, add this to `/etc/wsl.conf`, then run `wsl --shutdown` in PowerShell:
   ```ini
   [boot]
   systemd=true
   ```
3. Clone the repository into your Linux home directory, not under `/mnt/c`, where file access is slower and Linux file permissions aren't kept by default.

If you use Docker Desktop, you can turn on its WSL integration for the distribution instead of installing an engine there.

**On Windows:**

1. Open `C:\Windows\System32\drivers\etc\hosts` in an editor that you started as administrator, and add **only the first** [hosts line](#hosts-entries). The sandbox doesn't answer on `::1` from Windows.
2. Run `wsl --shutdown` in PowerShell, then open the distribution again. WSL generates its own `/etc/hosts` from the Windows file each time it starts, so entries you add directly in Linux are lost.
3. To open the dark app, install Ziti Desktop Edge for Windows.

Your Windows browser can then open the sandbox at <http://menu.local:8080>.

## macOS

1. Install Apple's command-line tools, which include Make and Git. The other basic tools come with macOS.
   ```bash
   xcode-select --install
   ```
2. Install a container engine: [Docker Desktop](https://docs.docker.com/desktop/setup/install/mac-install/), or Podman with [Homebrew](https://brew.sh):
   ```bash
   brew install podman podman-compose
   podman machine init
   podman machine start     # again after each restart of your Mac
   ```
3. Add both [hosts lines](#hosts-entries) to `/etc/hosts` with `sudo`. Without the second one, each `.local` lookup can take 5 seconds.
4. To open the dark app, install Ziti Desktop Edge for macOS.

## Linux: Fedora, RHEL and compatible

Includes CentOS Stream, Rocky Linux, AlmaLinux and Oracle Linux.

1. On everything except Fedora, turn on EPEL, which provides `podman-compose`:
   ```bash
   sudo dnf install epel-release                # CentOS Stream, Rocky Linux, AlmaLinux
   sudo dnf install oracle-epel-release-el9     # Oracle Linux 9
   ```
   For RHEL, follow the [EPEL instructions](https://docs.fedoraproject.org/en-US/epel/getting-started/).
2. Install the tools and Podman:
   ```bash
   sudo dnf install make git curl unzip tar openssh-clients podman podman-compose
   ```
   To use Docker instead, leave out the Podman packages and follow [Docker's instructions](https://docs.docker.com/engine/install/).
3. Add both [hosts lines](#hosts-entries) to `/etc/hosts` with `sudo`.
4. To open the dark app, install [`ziti-edge-tunnel`](https://openziti.io/docs/downloads).

Podman runs without root here. You don't need to turn off SELinux.

## Linux: Debian, Ubuntu and compatible

1. Install the tools:
   ```bash
   sudo apt update
   sudo apt install make git curl unzip tar openssh-client
   ```
2. Install Docker Engine with the Compose plugin from Docker's repository: [Ubuntu](https://docs.docker.com/engine/install/ubuntu/) or [Debian](https://docs.docker.com/engine/install/debian/). To run it without `sudo`, [add yourself to the `docker` group](https://docs.docker.com/engine/install/linux-postinstall/); members of that group effectively have root access.

   To use Podman instead: `sudo apt install podman podman-compose`. Distribution packages can be much older than the versions this project is tested with. If the sandbox doesn't start, use Docker.
3. Add both [hosts lines](#hosts-entries) to `/etc/hosts` with `sudo`.
4. To open the dark app, install [`ziti-edge-tunnel`](https://openziti.io/docs/downloads).

## Check your setup

```bash
make --version
docker compose version     # or: podman compose version
make sandbox-up
```

Then open <http://menu.local:8080>.

| Problem | What to do |
| :--- | :--- |
| `'docker' was not found` | `make` found neither engine. Install one as described above. |
| `podman compose` finds no provider | Install `podman-compose`. |
| `network already exists` | `make sandbox-up` was probably running twice at once. Run it again, once. |
| Startup hangs, and the `ziti-setup` log stays at `Waiting for OpenZiti controller to start...` | With Podman, this happens if you start the sandbox without `make`. Run `make sandbox-down`, then `make sandbox-up`. |
| The browser can't find `menu.local` | Check the hosts entries. With WSL, they belong in the Windows file. |

## Extra tools for some tasks

| Task | Extra tools |
| :--- | :--- |
| Build the example apps outside containers | Java 21 or later for the Java apps (Maven comes with the repository); Python 3.15 for the Python apps. |
| Build the Admin Console from source | Git and Node.js 18 or later, with `npm` |
| Run Ansible yourself against a remote host | Ansible. `deploy-ziti.sh --ssh` doesn't need it on your computer. |
| Create an Oracle Cloud host | OCI CLI, and OpenTofu or Terraform 1.6 or later ([details](infrastructure/oracle-cloud/README.md#-prerequisites)) |
| Manage Cloudflare as code | OpenTofu or Terraform 1.6 or later |
| Run the pull request checks | ShellCheck and Python 3, plus Java as above |
| Record the console demo video | Node.js, `ffmpeg` and `openssl` |
| Pin a new Baked Pasta Console release (maintainers) | `jq` and `awk` |
