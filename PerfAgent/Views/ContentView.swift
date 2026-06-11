//
//  ContentView.swift
//  PerfAgent — OpsMind iOS
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            AnalyzeView()
                .tabItem { Label("Analyze", systemImage: "waveform.path.ecg") }

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}

#Preview {
    ContentView()
}
