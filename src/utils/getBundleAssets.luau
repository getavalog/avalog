local AssetService = game:GetService("AssetService")

local getProductInfo = require("./getProductInfo")

export type BundleAsset = {
	id: number,
	assetType: Enum.AvatarAssetType,
}

const cache: { [number]: { BundleAsset } } = {}

--[[
Lists the assets in a bundle with their asset types, once per bundle. Yields. Returns nil if a request fails.
]]
const function getBundleAssets(bundleId: number): { BundleAsset }?
	const cached = cache[bundleId]
	if cached ~= nil then
		return cached
	end

	const success, details = pcall(AssetService.GetBundleDetailsAsync, AssetService, bundleId)
	if not success then
		warn(`Couldn't get details for bundle {bundleId}:`, details)
		return nil
	end

	const assets: { BundleAsset } = {}
	for _, item in details.Items do
		if item.Type ~= "Asset" then
			continue
		end

		const info = getProductInfo(item.Id, Enum.InfoType.Asset)
		const assetType = if info ~= nil then Enum.AvatarAssetType:FromValue(info.AssetTypeId) else nil
		if assetType == nil then
			return nil
		end

		table.insert(assets, {
			id = item.Id,
			assetType = assetType,
		})
	end

	cache[bundleId] = assets
	return assets
end

return getBundleAssets
