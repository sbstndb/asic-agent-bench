# Provenance

The RTL in solution/mixed_tensor.sv is an original reference implementation
for this benchmark. It shares one multiply-accumulate datapath between
matrix entries and uses an input buffer to permit overlap under backpressure.
Its floating-point datapath uses a fixed-point common unit for exact addition
before rounding to binary32. The independent grader computes expected values
with Python rational arithmetic. The reference RTL and grader do not import an
external tensor core.

[Open Compute Project OFP8 E4M3 encoding](https://www.opencompute.org/documents/ocp-8-bit-floating-point-specification-ofp8-revision-1-0-2023-12-01-pdf-1/)
· [OpenROAD Flow Scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts)

## Reference calibration

The sequential reference passed the independent RTL vectors and the fixed
ASAP7 flow at a 20 ns period. The grader reread the post-route report:
2,542.34 µm² of standard cells, +15,987.4 ps setup slack, +33.9008 ps hold
slack and zero detailed-route violations. The RTL bench measures 66 cycles
from input acceptance to the first result in either isolated mode. These
are reference measurements, not agent scores.
