---
packages:
  lua:amber:
    type: patch
---

## Support Rex block plugins

Plugins can declare custom block types with `rex.plugin` (Rex 1.1, experimental): the plugin's module tree is on `package.path` while the plugin loads, so Rex can find the block module.
