.PHONY: build-image list deploy destroy verify status shell capture help

LAB ?=
NODE ?=
IFACE ?=

help:
	@./scripts/lab.sh --help

build-image:
	@./scripts/lab.sh build-image

list:
	@./scripts/lab.sh list

deploy:
	@./scripts/lab.sh deploy "$(LAB)"

destroy:
	@./scripts/lab.sh destroy "$(LAB)"

verify:
	@./scripts/lab.sh verify "$(LAB)"

status:
	@./scripts/lab.sh status "$(LAB)"

shell:
	@./scripts/lab.sh shell "$(LAB)" "$(NODE)"

capture:
	@./scripts/lab.sh capture "$(LAB)" "$(NODE)" "$(IFACE)"
