OP_HOSTNAME := $(shell hostname)

ifneq ($(findstring example-domain,$(OP_HOSTNAME)),)
	OP_DOCKER_REGISTRY=registry.opntr.com/development
else
	OP_DOCKER_REGISTRY=development
endif

