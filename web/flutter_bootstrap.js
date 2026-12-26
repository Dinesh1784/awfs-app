{{flutter_js}}
{{flutter_build_config}}

// No service worker: this is a local admin app, and a cached worker kept serving
// old builds after updates. Remove any worker left from earlier builds.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then((regs) => regs.forEach((r) => r.unregister()));
}

_flutter.loader.load({});
