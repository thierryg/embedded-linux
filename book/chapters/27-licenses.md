# Licenses and Compliance {#ch-licenses}

Free software is not free of conditions. This chapter summarizes them for an engineer. It does not replace a lawyer.

## The main licenses {#sec-license-families}

License | Kind | Obligation when you distribute a product | Examples
---|---|---|---
[GPL]{.idx} 2 | Strong copyleft | Complete source of the program and scripts to build it; same license for derived works | Linux, BusyBox, U-Boot
GPL 3 | Strong copyleft | The same + information needed to install a modified version on *consumer* products; patents | bash, GDB, many GNU tools
[LGPL]{.idx} 2.1 / 3 | Weak copyleft | Source of the library; the user must be able to replace it | glibc, Qt, uClibc-ng
MPL 2 | Per file | Source of the modified files | Firefox
AGPL 3 | Network copyleft | Source also for users over a network | Some servers
MIT, BSD, ISC | Permissive | Keep the copyright notice | musl, LVGL, this book
Apache 2 | Permissive | The same + patents, list of changes | Android, Mbed TLS
Creative Commons | For documents, not for programs | BY: name the author; SA: same license; NC: no commercial use; ND: no modification | Documentation, images

: License families {#tbl-licenses}

::: history
The workshop presented the LGPL as a GPL "without the hereditary character". It is more precise to say that the library itself remains under copyleft, while programs that *use* it may have any license, on condition that the user can replace the library. The BSD license was described as "without any restriction": the notice must
be kept, and its absence from the documentation is the most frequent violation.
:::

## Frequent questions {#sec-license-questions}

**Must I publish my application?** Not if it only uses the kernel through system calls: the kernel's own license text says that this is normal use. Yes, if it includes GPL code or is linked with a GPL library, `readline` for example.

**Static linking with the LGPL?** Possible, but you must give the object files, so that the user can link again with a modified library. Dynamic linking is simpler. With musl (MIT), the question does not exist.

**Proprietary kernel modules?** Many kernel developers consider that every module is a work derived from the kernel. Companies ship some; the risk is theirs. A driver in user space, or a published driver, avoids the problem.

**Must I send the source to everybody?** To those who receive the product. The simplest is to deliver the source with it, or publish an archive; a written offer valid for three years is another way under version 2.

**Is it enough to give a link to kernel.org?** No: you must give *your* version, with your patches, your configuration, and the scripts, and stay able to give it.

**GPL 3 and secure boot?** Version 3 requires, for consumer products, that the user can install a modified version. Many manufacturers exclude GPL 3 programs from their products for this reason. BusyBox and toybox replace most GNU tools.

## Doing it in practice {#sec-compliance}

1. Decide on a list of accepted licenses **at the start** of the project. In Yocto: `INCOMPATIBLE_LICENSE = "GPL-3.0* LGPL-3.0*"`.
2. Produce the documents at each release:

```
$ make legal-info            # Buildroot: output/legal-info/
manifest.csv  licenses/  sources/  host-manifest.csv  …
```

In Yocto, `tmp/deploy/licenses/` and the class `archiver` do the same.

3. Show the licenses in the device or its documentation.
4. Test the archive of sources: someone who is not in the project must be able to build with it.
5. Keep everything, toolchain included, as long as the product is sold and for the following years.

::: exercises
1. Run `make legal-info` in lab 11. Which packages are under GPL? Where are the sources that must be delivered?
2. A supplier gives you a `.ko` file without source, compiled for Linux 5.10. List the technical and legal problems.
:::
