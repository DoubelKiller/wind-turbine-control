PYTHON ?= python3
.PHONY: check plot

check:
	$(PYTHON) -B verify.py

plot:
	$(PYTHON) -B plot.py
