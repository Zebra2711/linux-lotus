# Linux Tachyon
This is a fork of the [Clear Linux](https://github.com/clearlinux-pkgs/linux)
kernel patchset.


# Why the fork?
Intel [announced on the 18th of
July](https://community.clearlinux.org/t/all-good-things-come-to-an-end-shutting-down-clear-linux-os/10716),
that they are shutting down their Clear Linux distribution.

When I ([JeremyStarTM](https://git.staropensource.de/JeremyStarTM)) and
[yarost12](https://git.staropensource.de/yarost12) (both maintainers of the
[linux-clear AUR package](https://aur.archlinux.org/pkgbase/linux-clear))
heard the news, we were disappointed to know that we wouldn't be able to
maintain and update our package anymore. To avoid dropping the package, we
opted into forking the patchset and maintaining it ourselves whilst adding
a call to action to our package to get attention from other developers.


# Usage
> [!IMPORTANT]
> Patching and compiling the kernel with this patchset manually is
> only recommended for advanced users (you likely are one, but still).
> 
> If you just want to use a precompiled and ready-to-run kernel patched
> with this patchset, please see the [packages we offer](#packages) instead.

This patchset requires a kernel source tree in order to be useful.
Please make sure that your source tree is roughly the same version as this
patchset expects (see the `/metadata` file). If your source tree is slightly
newer than this patchset expects, then do not fret. Everything might still
work out perfectly, except for maybe one or two patches that won't apply
correctly.

There are two routes to patch the kernel source tree:
1. cloning and patching using Tachyon tooling
2. patching an external source tree

## 1. Cloning & patching using Tachyon tooling
This approach is the recommended one. It will patch a kernel matching the version
that the Tachyon patchset expects and will be a bit easier to manage and patch.

To do this, simply execute these commands inside the cloned Tachyon repository:
```bash
./scripts/linux.sh download
./scripts/linux.sh patches-apply
```

This downloads the Linux kernel and applies all standard patches ([more on that
below](#using-a-different-or-multiple-patch-list-s)). Now, to compile the
kernel, simply `cd linux` and configure & compile the kernel as usual.

Updating the kernel is also quite easy. Simply `git pull` inside the Tachyon
repository and then execute the two commands listed above. Now (potentially
configure and) compile the kernel, and you're done!

## 2. Patching an external source tree
This approach is a bit harder than the other one. It will patch a kernel
source tree that is not directly managed by Tachyon tooling and may not
match the version that the Tachyon patchset expects. It however
will only slightly deviate in what's explained in route 1 above.

To get started, execute the following command inside the cloned Tachyon
repository:
```bash
ln -vs "$PATH_TO_SRCTREE" linux
./scripts/linux.sh patches-apply
```

This will symlink your external source tree to `$TACHYON_REPOSITORY/linux`
(only execute this once) and then apply all patches. Now simply configure
and compile the kernel as usual. Just don't forget to replace
`$PATH_TO_SRCTREE` with the absolute or relative path to your external source
tree.

Updating the kernel is a bit trickier. First of all, make sure to update
the external kernel source tree to the version you want. Second, `git pull`
the Tachyon repository to the newest version (or `git checkout` to some
other tag or commit). Lastly, execute `./scripts/linux.sh patches-apply`
again to reapply all patches and then (potentially reconfigure and)
compile the kernel. After that, you're done!


## Using a different or multiple patch list(s)
If you want to apply experimental patches or use custom patch lists
(make sure to place them at the root of the Tachyon source tree),
simply append the file names of the patch lists **without their `.txt`
extension** to the `./scripts/linux.sh patches-apply` command.

Note however, **that the `patch_list.txt` patch list will no longer
be applied automatically anymore unless specified explicitly**.

Here's an example on how to apply the default patch list and our
experimental patches:
```bash
./scripts/linux.sh patches-apply patch_list patch_list_exp
```


# Packages
We offer packages for easily building and installing the Linux kernel with the
Tachyon patchset applied. Below are listed all packages that we maintain.

Some packages may also have precompiled variants, depending on the distribution
or packaging method.

- [Arch Linux (AUR linux-tachyon)](https://aur.archlinux.org/pkgbase/linux-tachyon)
  (precompiled packages available in the [Chaotic AUR](https://aur.chaotic.cx))
