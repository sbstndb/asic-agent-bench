ENTRY(_start)
SECTIONS {
  . = 0x80;
  .boot : { *(.boot) }
  .text : { *(.text.init) *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) }
  .data : { *(.data .data.* .sdata .sdata.*) }
  .bss : { *(.bss .bss.* .sbss .sbss.* COMMON) }
  ASSERT(. < 0x18000, "image overlaps reserved stack")
}
