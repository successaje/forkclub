// Fork Club web app settings. The defaults point at the Onyx deployment.
// Override any of them in the URL, e.g. ?preset=local for a gnodev chain,
// or ?lens=gno.land/r/.../forkclub/v1&commons=...&rpc=...&chain=...
(function () {
  const NS = "g19d0542l4vx60axmj5yhune5u2a7tcqaja0ak97";
  const presets = {
    mainnet: {
      network: "Gno.land mainnet",
      rpc: "https://rpc.gno.land",
      chainId: "gnoland-1",
      gnoweb: "https://gno.land",
      lens: `gno.land/r/${NS}/forkclub/v1`,
      commons: `gno.land/r/${NS}/forkclub/commons/v1`,
    },
    onyx: {
      network: "Onyx testnet",
      rpc: "https://rpc.onyx.testnets.gno.land",
      chainId: "onyx-1",
      gnoweb: "https://onyx.testnets.gno.land",
      lens: `gno.land/r/${NS}/forkclub/v1`,
      commons: `gno.land/r/${NS}/forkclub/commons/v1`,
    },
    local: {
      network: "Local gnodev",
      rpc: "http://127.0.0.1:26657",
      chainId: "dev",
      gnoweb: "http://127.0.0.1:8888",
      lens: "gno.land/r/forkclub/v1",
      commons: "gno.land/r/forkclub/commons/v1",
    },
  };
  const q = new URLSearchParams(location.search);
  const cfg = Object.assign({}, presets[q.get("preset")] || presets.onyx);
  if (q.get("net")) cfg.network = q.get("net");
  for (const [key, param] of [["rpc", "rpc"], ["chainId", "chain"], ["gnoweb", "gnoweb"], ["lens", "lens"], ["commons", "commons"]]) {
    if (q.get(param)) cfg[key] = q.get(param);
  }
  window.FORKCLUB_CONFIG = cfg;
})();
