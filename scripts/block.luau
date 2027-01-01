-- While C is held: is the shield before the body, upright and seen? Used with scripts/looks.luau.
local character = game.Players.LocalPlayer.Character
local shield = character.Gear:FindFirstChild("Shield")
if not shield then return "FAILED no shield" end
local root = character.HumanoidRootPart.CFrame
local ahead, up, at = shield.CFrame.LookVector:Dot(root.LookVector), shield.CFrame.UpVector.Y, root:PointToObjectSpace(shield.Position)
local ok = ahead > 0.95 and up > 0.95 and at.Z < -0.8 and shield.Transparency < 0.05
return string.format("%s block: ahead %.2f, upright %.2f, at %.1f %.1f %.1f, see-through %.2f", if ok then "ok" else "FAILED", ahead, up, at.X, at.Y, at.Z, shield.Transparency)
