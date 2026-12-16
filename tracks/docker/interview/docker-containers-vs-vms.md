---
id: docker-containers-vs-vms
track: docker
level: beginner
title: "Containers vs virtual machines: what is isolated, what is shared?"
---
Explain the difference between a container and a virtual machine. What is isolated, and what is shared?

## Key points
- A container is a process on the host; all containers share the host's kernel.
- A virtual machine runs its own kernel on virtualised hardware through a hypervisor.
- Namespaces isolate what a process can see: PIDs, network, mounts, hostname, users, IPC.
- Cgroups limit what a process can use: CPU, memory, PIDs, IO.
- Containers start in milliseconds and cost little memory; VMs boot an OS and reserve memory.
- The shared kernel makes the isolation boundary weaker: a kernel exploit can escape a container.
- A Linux container needs a Linux kernel, so Docker Desktop on macOS and Windows runs a Linux VM.

## Model answer
A virtual machine virtualises hardware. A hypervisor gives each VM virtual CPUs, memory and devices, and the VM boots its own complete operating system with its own kernel. Isolation sits at the hardware boundary, which is strong, but every VM pays for a full OS: boot time in seconds or minutes, and memory reserved up front.

A container is an ordinary process on the host that the kernel isolates with two features. Namespaces control what it can see: its own process tree, so it is PID 1; its own network stack and interfaces; its own mount table and root filesystem; its own hostname and, optionally, its own user ids. Cgroups control what it can use: memory, CPU, PIDs and IO. The image only supplies the filesystem; there is no guest kernel. So a container starts in milliseconds and costs about as much as the process itself, which is why you run dozens per host.

What is shared is the kernel. Every container makes system calls into the same host kernel, so a kernel vulnerability can become a container escape. That is why you still drop root, drop capabilities and keep seccomp on. When you need a hard boundary between tenants, you use VMs, or sandboxes such as gVisor, Kata Containers or Firecracker microVMs that put a kernel boundary back. It also explains why a Linux image cannot run natively on a macOS or Windows kernel: Docker Desktop runs a small Linux VM.

## Follow-ups
### Can a container run a different Linux distribution from the host?
Yes. The distribution is just the userland files in the image; the kernel is always the host's. What it cannot do is need a different kernel version or kernel module than the host provides.

### What does `--privileged` do?
It gives the container every capability, access to all host devices, and turns off seccomp and AppArmor confinement. It is close to running on the host as root and is almost never needed.

### What is rootless Docker?
The daemon and containers run as an unprivileged user, with user namespaces mapping container root to an unprivileged host uid. An escape then lands as that ordinary user, not root on the host.

### Why are containers not a security boundary by default?
The default isolation is good, but the kernel's attack surface is shared and large. Treat containers from different trust levels as needing more: a VM or a sandboxed runtime.
