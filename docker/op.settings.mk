OP_HOSTNAME := $(shell hostname)

# Hosts inside this domain push to the shared registry; everything else builds
# under a local name only. Replace the marker below with the real domain.
OP_REGISTRY_DOMAIN := example-domain

ifeq ($(findstring $(OP_REGISTRY_DOMAIN),$(OP_HOSTNAME)),$(OP_REGISTRY_DOMAIN))
	OP_DOCKER_REGISTRY=registry.opntr.com/development
else
	OP_DOCKER_REGISTRY=development
endif

