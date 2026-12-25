//
//  TopTabView.swift
//  TrainingLab
//
//  Created by Justus Besser on 02.04.23.
//  Copyright © 2023 Justus Besser. All rights reserved.
//

import SwiftUI
import SwiftData

struct TopTabView: View {
    
    var workouts: [Workout]
    
    @State private var tabViewSelection = 0
    @Namespace private var zoom
    /// A paged TabView needs a fixed height: a two-line title and the line
    /// above it, growing with Dynamic Type.
    @ScaledMetric(relativeTo: .title2) private var height: CGFloat = 156
    @Environment(\.appTheme) private var theme

    /// Below the card for its shadow in a frosted style, which the pages
    /// would cut off.
    private var shadowRoom: CGFloat { theme.geometry.frostedCards ? 14 : 0 }
    
    var body: some View {
        TabView(selection: $tabViewSelection) {
            // Pages keyed by workout, so a changed list doesn't show one
            // workout's card under another's page; the tag keeps the
            // selection a position.
            ForEach(Array(workouts.enumerated()), id: \.element.id) { index, workout in
                NavigationLink {
                    WorkoutPreviewiOS(workout: workout)
                        .navigationTransition(.zoom(sourceID: workout.id, in: zoom))
                } label: {
                    FeaturedWorkoutCard(workout: workout)
                        .zoomSource(id: workout.id, in: zoom)
                }
                .buttonStyle(.pressable)
                .padding(.bottom, shadowRoom)
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: height + shadowRoom, alignment: .center)
        // Rebuilt for a new style: a card here once kept the old colors for a
        // few seconds. The selection lives outside, so the page stays.
        .id(theme)
    }
}

struct TopTabView_Previews: PreviewProvider {
    static var previews: some View {
        TopTabView(workouts: [.init(id: "id", infoText: "infoText", isUserGenerated: false, muscleGroup: 2, setLength: 2, straightSets: false, difficultyInt: 2, name: "name", duration: 5, exercisesSequenceID: [], finishedExercisesSequence: [], workoutActivityType: 5, workoutSessionLocation: 5)])
    }
}
