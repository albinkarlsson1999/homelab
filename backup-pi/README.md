# backup-pi

An off-site backup target for my homelab, built on a Raspberry Pi Zero 2 W and an old 3.5" hard drive. It sits at a family member's home and receives encrypted, append-only [restic](https://restic.net/) backups from my Proxmox server every night.

> **Status:** work in progress. Hardware is being tested at home before the box is moved off-site.

## Why

My server holds things that can't be replaced, mainly photos and videos. A local copy protects against a dead drive, but not against fire, theft or water damage at home. This box keeps a copy somewhere else, using hardware I already had lying around.

The goal is a box that can sit untouched for years: nothing to babysit, and simple enough that someone non-technical can power-cycle it or swap an SD card over the phone.

## How it works

```
 Home                                        Off-site
┌──────────────────────┐                    ┌───────────────────────────┐
│ Proxmox server       │                    │ Raspberry Pi Zero 2 W     │
│  restic (nightly)  ──┼── WireGuard VPN ──►│  rest-server --append-only│
│                      │                    │           │               │
│ UniFi gateway        │                    │           ▼               │
│  WireGuard server    │◄── Pi dials home ──│  3.5" HDD (ext4)          │
│                      │                    │                           │
│ Home Assistant  ◄────┼── daily status ────│  status script (JSON)     │
└──────────────────────┘                    └───────────────────────────┘
```

- **The Pi dials home.** It runs as a WireGuard client of my UniFi gateway, with `PersistentKeepalive`, so it works behind any NAT at the remote site and needs no port forwarding there.
- **Append-only.** The server can add new snapshots but cannot delete or overwrite existing ones. A compromised server, or ransomware, can't wipe the backups. Pruning is done locally on the Pi.
- **Encrypted at rest.** restic encrypts everything client-side. Whoever holds the disk can't read it without the repository password.
- **The disk sleeps** between backups and spins up only when data arrives.
- **Health reporting.** A small script sends a daily JSON status (SMART values, disk usage, temperature, last backup) to a Home Assistant webhook. Home Assistant alerts me if a report is missing for more than 26 hours.

## Hardware

| Part | Notes |
|---|---|
| Raspberry Pi Zero 2 W | Runs Raspberry Pi OS Lite (64-bit) from a microSD card |
| Ethernet / USB hub HAT | Wired networking plus USB-A ports for the disk adapter |
| 3.5" WD Blue HDD | Tested with `smartctl` and a full `badblocks` read pass before use |
| USB 3.0 to SATA adapter | Powered by 12 V |
| 12 V power supply | Feeds the disk, the fan and the buck converter |
| 12 V → 5.1 V buck converter | Powers the Pi through GPIO pins 2/4 (5 V) and 6 (GND) |
| 12 V fan + logic-level MOSFET | Runs only during the nightly backup window |
| Spare microSD card | Pre-flashed clone kept next to the box |

## Software

Everything runs natively under systemd, with no Docker, to keep RAM usage and SD card writes low on 512 MB of RAM.

- `rest-server`: the restic REST backend, append-only, one private repository per user
- `wireguard-tools`: VPN client
- `smartmontools`: SMART monitoring
- `gpiod`: fan control
- `restic`: local pruning on the Pi
- `unattended-upgrades`: automatic security updates

### SD card longevity

- journald logs kept in RAM (`Storage=volatile`)
- swap disabled
- hardware watchdog enabled through systemd

## Setup

> TODO: step-by-step guide, filled in as I go.

1. Flash Raspberry Pi OS Lite (64-bit) with Raspberry Pi Imager: hostname, user, SSH with public-key auth only.
2. Install packages and apply the SD card tweaks.
3. Configure WireGuard as a client of the home gateway.
4. Format the disk as ext4 and mount it by UUID with `nofail`.
5. Install `rest-server` and its systemd unit (`RequiresMountsFor=` the repo path).
6. Run the first backup at home, directly to the disk.
7. Set up the status script and its systemd timer.
8. Clone the finished SD card to the spare.

## Lessons learned

- **Test the whole chain, not just the disk.** A USB disconnect during `badblocks` looked like a failing adapter. It turned out to be the laptop being moved mid-test.
- **Cheap microSD cards lie.** A card sold as 16 GB reported 4 GB. Every new card now goes through `f3probe --destructive` first.
- **Watch the USB-SATA bridge.** Some bridges need `smartctl -d sat` and can interrupt long SMART self-tests with their own sleep timers.

## Roadmap

- [ ] Wired networking through the HAT, Wi-Fi disabled
- [ ] Nightly restic backups over WireGuard
- [ ] Home Assistant status reporting and alerts
- [ ] Fan control during the backup window
- [ ] Separate repositories for other family members
- [ ] Off-site backup in the other direction for the remote site's own data

## Security notes

No secrets live in this repository. WireGuard keys, restic passwords, the rest-server `htpasswd` file and webhook IDs are kept in a private repo. Example configs use placeholders.
