/* glibc 2.11 on Kobo firmware 4 reads .rel.dyn and .rel.plt as one table when
   a library is loaded with RTLD_NOW. LLD puts .ARM.exidx between them. */
SECTIONS { .rel.plt : { *(.rel.plt) } } INSERT AFTER .rel.dyn;
