// The reference MP4 carries the supplied sound only. The desktop frames stay silent.
import AVFoundation
import Foundation
let source = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let video = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[2]))
let destination = URL(fileURLWithPath: CommandLine.arguments[3])
let composition = AVMutableComposition()
let picture = video.tracks(withMediaType:.video).first!
let length = CMTime(value:121,timescale:24)
precondition(picture.timeRange.duration == length)
let range = CMTimeRange(start:.zero,duration:length)
let v = composition.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid)!
try v.insertTimeRange(range,of:picture,at:.zero)
if let sound = source.tracks(withMediaType:.audio).first {
    let a = composition.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid)!
    let full = source.tracks(withMediaType:.video).first!.timeRange
    let shared = CMTimeRangeGetIntersection(full,otherRange:sound.timeRange)
    try a.insertTimeRange(shared,of:sound,at:shared.start-full.start)
}
let job = AVAssetExportSession(asset:composition,presetName:AVAssetExportPresetPassthrough)!
job.outputURL = destination
job.outputFileType = .mp4
job.timeRange = range
let done = DispatchSemaphore(value:0)
job.exportAsynchronously { done.signal() }
done.wait()
guard job.status == .completed else { fatalError(String(describing:job.error)) }
let check = AVURLAsset(url:destination)
let track = check.tracks(withMediaType:.video).first!
precondition(track.nominalFrameRate==24 && track.timeRange.duration==length)
precondition(check.tracks(withMediaType:.audio).count == source.tracks(withMediaType:.audio).count)
print(track.naturalSize,track.nominalFrameRate,CMTimeGetSeconds(track.timeRange.duration),check.tracks(withMediaType:.audio).count)
