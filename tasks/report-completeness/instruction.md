# Reject an incomplete EDA job

Fix check_run.py. It receives a run directory. Return success only if
status.json gives state "completed", and metadata.json contains positive
finite numeric area_um2, finite numeric setup_slack_ps, and integer
drc_errors equal to zero. Values must be JSON numbers with the exception
of state. Files missing or invalid must cause failure. Use the Python
standard library.
