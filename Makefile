PYTHON ?= python3
.PHONY: check plot

check:
	$(PYTHON) -B verify.py
	$(PYTHON) -B check_slx.py
	$(PYTHON) -B sweep_report.py --check

plot:
	$(PYTHON) -B plot.py
	$(PYTHON) -B sweep_report.py
