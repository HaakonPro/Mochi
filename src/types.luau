export type WindowConfig = {
	Title: string,
	Flag: string,
	SubTitle: string?,
	Tags: { { Title: string, Color: Color3 } }?,
}

export type NotificationConfig = {
	Title: string,
	Flag: string,
	Content: string,
	Icon: (string | number)?,
	Duration: number?,
}

export type HomeTabConfig = {
	Flag: string,
	Version: string?,
	DiscordInvite: string?,
	SupportedExecutors: { string }?,
	UnsupportedExecutors: { string }?,
	Changelog: {
		Title: string,
		Date: string,
		Content: string,
	}?,
}

return nil
