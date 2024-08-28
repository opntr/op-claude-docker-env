OP_HOSTNAME := $(shell hostname)

ifneq ($(filter %example-domain%,$(HOSTNAME)),)
	OP_DOCKER_REGISTRY=registry.opntr.com/development
else
	OP_DOCKER_REGISTRY=development
endif

