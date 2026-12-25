return {
	{
		Version = "v1.3.1 (Atlas Clean)",
		Changes = {
			"100% open-source auditable build — zero Luraph binary blobs",
			"Fixed secret leak: Webhook URLs, Dashboard API key, and discard lists excluded from Config.Export/Import and isolated in atlas/_secrets.json",
			"Hardened WebSocket relay: opt-in default, iterative backoff reconnect, strict Discord HTTPS webhook validation, PNG header + randomized GUID multipart boundary",
			"Wired Discord Webhook tab (periodic status embeds, test button, dashboard link copy) and disconnect alert + Auto Rejoin",
			"Wired UI QoL controls: Window Scale, Mobile Toggle + Start Minimized, Hide 3D Rendering, Hide BSS UI, Hide Other Players (all auto-restored on close)",
			"Fixed dead Copy Discord button, duplicate duped_tokens_open binding, sticky _G.loading guard, unsafe executor probe crashes, and death-loop hangs",
		},
	},
	{
		Version = "v1.3.0 (Upstream Chris12089/atlasbss)",
		Changes = {
			"Initial open-source rewrite release under AGPL-3.0-only",
		},
	},
}
