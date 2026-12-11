# Keep a stream register stable under backpressure

Fix stream.v without changing its ports. Implement a one-entry registered
ready/valid stage with no fall-through and no bubbles when both sides
are ready. Reset is synchronous and clears the valid flag.
