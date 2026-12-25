PYTHON ?= python3
.PHONY: check plot

check:
	$(PYTHON) -B verify.py
	$(PYTHON) -B check_slx.py

plot:
	$(PYTHON) -B plot.py
