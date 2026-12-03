# Src Go Engineering

### Storage stays inside the owning service's infrastructure (R45)

Database, table and collection access belongs to the `infrastructure`
tree of each service. Do not create shared integration or tool packages
that directly access the storage of two or more services. Duplication is
acceptable here because it keeps ownership boundaries. Expose the
necessary behavior through consumer-local interfaces.
