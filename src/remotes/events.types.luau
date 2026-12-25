const Types = require("@s/types")

export type ItemData = {
	Name: string,
}

export type EquipData = {
	Type: string,
	Category: "Accessory" | "Collector",
}

export type Events = {
	-- RemoteEvents
	PlayerActivesCommand: (data: ItemData) -> (),
	PlanterModelCollect: (actor_id: number) -> (),

	-- RemoteFunctions
	ItemPackageEvent: (action: string, data: EquipData) -> boolean,
}
