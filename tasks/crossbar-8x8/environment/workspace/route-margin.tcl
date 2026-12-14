# Reserve extra slack during global route to absorb extraction differences
# and the faster hold paths of the independent FF analysis.
set ::env(SETUP_SLACK_MARGIN) 45
set ::env(HOLD_SLACK_MARGIN) 70
set ::env(SLEW_MARGIN) 35
