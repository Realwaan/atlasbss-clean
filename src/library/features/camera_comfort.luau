-- Third-person display filter. Keep the controller's position, zoom and focus.
const Services = require("@s/services")
const Config = require("@s/core/config")
const State = require("@s/state")

const RESTORE = "AtlasCameraComfortRestore"
const PRESENT = "AtlasCameraComfortPresent"
const SETTLE_TIME = 0.10
const COMBAT: { [string]: boolean } = {
	combat = true, antchallenge = true, vicious = true, windy = true, rbc = true,
}
local bound = false
local previous_camera: Camera?
local previous_subject: Instance?
local previous_view: CFrame?
local original: CFrame?
local settling_target: CFrame?

-- Feed the controller its own frame on the next update. Never roll back a
-- newer camera write (for example, a cutscene taking over between frames).
const function restore()
	const camera = previous_camera
	const raw = original
	original = nil
	if camera and raw and camera == workspace.CurrentCamera and camera.CFrame == previous_view
		and camera.CameraSubject == previous_subject and camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CFrame = raw
	end
end

const function reset()
	original = nil
	settling_target = nil
	previous_camera = nil
	previous_subject = nil
	previous_view = nil
end

const function present(dt: number)
	-- Consume a visual cue from the current frame. A saved preference alone
	-- must never affect walking or keep the camera filter active after a cancel.
	const travel = State.TweenCameraFrame
	State.TweenCameraFrame = nil
	const camera = workspace.CurrentCamera
	const primary, secondary = State.Task1, State.Task2
	if (primary and COMBAT[primary.Name]) or (secondary and COMBAT[secondary.Name])
		or not camera or not camera.CameraSubject or Services.VRService.VREnabled
		or (camera.CameraType ~= Enum.CameraType.Custom and camera.CameraType ~= Enum.CameraType.Follow)
		or (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1
		or Services.UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		reset()
		return
	end

	const raw = camera.CFrame
	const last = previous_view
	-- Finish easing a stationary target. A new turn after travel belongs to the player.
	const target = settling_target
	if (not travel and (not target or target:AngleBetween(raw) > 0.0001))
		or camera ~= previous_camera or previous_subject ~= camera.CameraSubject or not last then
		settling_target = nil
		previous_camera = camera
		previous_subject = camera.CameraSubject
		previous_view = raw
		return
	end

	const angle = last:AngleBetween(raw)
	if angle < 0.0001 then
		settling_target = nil
		previous_view = raw
		return
	end

	-- Limit large turns, then ease into the final orientation along the short arc.
	-- Bound a stalled frame so the entire outstanding turn never lands in one frame.
	const elapsed = math.clamp(dt, 0, 1 / 20)
	const speed = math.rad(math.clamp(Config.State.camera_turn_rate, 60, 300))
	const alpha = math.min(speed * elapsed / angle, 1 - math.exp(-elapsed / SETTLE_TIME))
	original = raw
	settling_target = raw
	camera.CFrame = last.Rotation:Lerp(raw.Rotation, alpha) + raw.Position
	previous_view = camera.CFrame
end

return function(enabled: boolean)
	if enabled == bound then return end
	State.TweenCameraFrame = nil
	const run = Services.RunService
	if enabled then
		run:BindToRenderStep(RESTORE, Enum.RenderPriority.First.Value, restore)
		run:BindToRenderStep(PRESENT, Enum.RenderPriority.Last.Value, present)
	else
		run:UnbindFromRenderStep(RESTORE)
		run:UnbindFromRenderStep(PRESENT)
		restore()
		reset()
	end
	bound = enabled
end
