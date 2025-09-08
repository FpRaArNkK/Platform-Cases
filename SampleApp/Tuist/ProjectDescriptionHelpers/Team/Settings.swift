//
//  Settings.swift
//  SampleApp
//
//  Created by 박민서 on 9/8/25.
//

import ProjectDescription

public enum BaseSettings {
    public static let baseInfoPlist: [String: Plist.Value] = [
        "CFBundleDevelopmentRegion": "ko_KR",
        "UISupportedInterfaceOrientations": [
            "UIInterfaceOrientationPortrait"
        ],
        "UISupportedInterfaceOrientations~ipad": [
            "UIInterfaceOrientationPortrait",
            "UIInterfaceOrientationPortraitUpsideDown",
            "UIInterfaceOrientationLandscapeLeft",
            "UIInterfaceOrientationLandscapeRight"
        ]
    ]
}
