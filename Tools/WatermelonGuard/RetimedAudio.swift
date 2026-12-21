import AVFoundation
import Foundation
let original=AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[1]))
let previous=AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[2]))
let master=AVURLAsset(url:URL(fileURLWithPath:CommandLine.arguments[3]))
let composition=AVMutableComposition()
let video=master.tracks(withMediaType:.video).first!
let length=CMTime(value:1026,timescale:60)
let v=composition.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid)!
try v.insertTimeRange(CMTimeRange(start:.zero,duration:length),of:video,at:.zero)
// Keep the later soundtrack at its existing timecode. Only the supplied
// opening changes speed. Fade the two recordings across the short join.
let join=CMTime(value:296,timescale:60)
let resume=CMTime(value:301,timescale:60)
let overlap=CMTimeRange(start:join,end:resume)
var volumes=[AVAudioMixInputParameters]()
for (i,clip) in [original,previous].enumerated(){
    guard let audio=clip.tracks(withMediaType:.audio).first else {continue}
    let a=composition.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid)!
    let level=AVMutableAudioMixInputParameters(track:a)
    if i==0 {
        let range=audio.timeRange
        try a.insertTimeRange(range,of:audio,at:.zero)
        a.scaleTimeRange(CMTimeRange(start:.zero,duration:range.duration),toDuration:resume)
        level.setVolumeRamp(fromStartVolume:1,toEndVolume:0,timeRange:overlap)
    } else {
        let range=CMTimeRange(start:join,end:min(length,audio.timeRange.end))
        try a.insertTimeRange(range,of:audio,at:join)
        level.setVolumeRamp(fromStartVolume:0,toEndVolume:1,timeRange:overlap)
    }
    volumes.append(level)
}
let mix=AVMutableAudioMix()
mix.inputParameters=volumes
let job=AVAssetExportSession(asset:composition,presetName:AVAssetExportPresetHighestQuality)!
job.audioMix=mix
job.audioTimePitchAlgorithm = .spectral
job.outputURL=URL(fileURLWithPath:CommandLine.arguments[4])
job.outputFileType = .mp4
job.timeRange=CMTimeRange(start:.zero,duration:length)
let done=DispatchSemaphore(value:0)
job.exportAsynchronously{done.signal()}
done.wait()
guard job.status == .completed else {fatalError(String(describing:job.error))}
let check=AVURLAsset(url:job.outputURL!)
let track=check.tracks(withMediaType:.video).first!
print(track.nominalFrameRate,track.naturalSize,CMTimeGetSeconds(track.timeRange.duration),check.tracks(withMediaType:.audio).count)
precondition(track.nominalFrameRate==60 && track.timeRange.duration==length)
