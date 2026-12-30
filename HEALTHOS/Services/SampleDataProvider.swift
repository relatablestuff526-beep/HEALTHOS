import Foundation

/// Generates clearly labeled Educational Sample Data across all 25 subsystems.
/// Never mixed silently with real user data; every generated object carries
/// `.educationalSample(datasetName: "HEALTHOS Clinical Demo v1")`.
public enum SampleDataProvider {
    public static let datasetName = "HEALTHOS Clinical Demo v1"
    public static var sampleSource: DataSourceAttribution {
        .educationalSample(datasetName: datasetName)
    }

    public static func generateEducationalDataset(referenceDate: Date = Date()) -> HealthVaultSnapshot {
        let cal = Calendar.current
        var vitals: [VitalSample] = []
        var bpReadings: [BloodPressureReading] = []
        var sleepSessions: [SleepSession] = []
        var workouts: [WorkoutRecord] = []
        var nutrition: [NutritionEntry] = []
        var hydration: [HydrationEntry] = []
        var moodEntries: [MoodJournalEntry] = []

        // 14 days of deterministic educational telemetry
        for dayOffset in (0..<14).reversed() {
            guard let day = cal.date(byAdding: .day, value: -dayOffset, to: referenceDate) else { continue }
            let morning = cal.date(bySettingHour: 7, minute: 30, second: 0, of: day) ?? day
            let afternoon = cal.date(bySettingHour: 14, minute: 0, second: 0, of: day) ?? day
            let evening = cal.date(bySettingHour: 19, minute: 0, second: 0, of: day) ?? day
            let wave = Double(dayOffset % 5)

            // Cardiac
            vitals.append(VitalSample(kind: .heartRate, value: 68 + wave * 3.0, timestamp: afternoon, source: sampleSource, notes: "Sample daytime reading"))
            vitals.append(VitalSample(kind: .restingHeartRate, value: 57 + Double(dayOffset % 4), timestamp: morning, source: sampleSource))
            vitals.append(VitalSample(kind: .hrvSDNN, value: 54 + Double((14 - dayOffset) % 6) * 4.0, timestamp: morning, source: sampleSource))
            if dayOffset % 3 == 0 {
                vitals.append(VitalSample(kind: .vo2Max, value: 44.5 + Double(dayOffset % 3) * 0.4, timestamp: afternoon, source: sampleSource))
            }

            // Respiratory
            vitals.append(VitalSample(kind: .oxygenSaturation, value: 98.0 - Double(dayOffset % 2), timestamp: morning, source: sampleSource))
            vitals.append(VitalSample(kind: .respiratoryRate, value: 14.2 + Double(dayOffset % 3) * 0.6, timestamp: morning, source: sampleSource))
            if dayOffset % 4 == 0 {
                vitals.append(VitalSample(kind: .peakExpiratoryFlow, value: 495 + wave * 8, timestamp: morning, source: sampleSource))
                vitals.append(VitalSample(kind: .fev1, value: 3.65, timestamp: morning, source: sampleSource))
            }

            // Hearing & Mobility
            vitals.append(VitalSample(kind: .environmentalAudio, value: 62 + wave * 5.0, timestamp: afternoon, source: sampleSource))
            vitals.append(VitalSample(kind: .headphoneAudio, value: 68 + wave * 3.5, timestamp: evening, source: sampleSource))
            vitals.append(VitalSample(kind: .walkingSpeed, value: 1.32 + Double(dayOffset % 3) * 0.04, timestamp: afternoon, source: sampleSource))
            vitals.append(VitalSample(kind: .stepLength, value: 74 + Double(dayOffset % 4), timestamp: afternoon, source: sampleSource))
            vitals.append(VitalSample(kind: .walkingAsymmetry, value: 1.8 + Double(dayOffset % 3) * 0.5, timestamp: afternoon, source: sampleSource))
            vitals.append(VitalSample(kind: .doubleSupportTime, value: 26.5 + Double(dayOffset % 3) * 0.8, timestamp: afternoon, source: sampleSource))
            vitals.append(VitalSample(kind: .steps, value: 7800 + Double(dayOffset % 5) * 950, timestamp: evening, source: sampleSource))
            vitals.append(VitalSample(kind: .activeEnergy, value: 460 + Double(dayOffset % 4) * 75, timestamp: evening, source: sampleSource))

            // Blood Pressure (every 2 days)
            if dayOffset % 2 == 0 {
                bpReadings.append(BloodPressureReading(
                    systolic: 117 + (dayOffset % 4) * 2,
                    diastolic: 75 + (dayOffset % 3),
                    pulse: 62 + (dayOffset % 4),
                    arm: .left,
                    posture: .seated,
                    timestamp: morning,
                    source: sampleSource,
                    notes: "Educational sample cuff reading"
                ))
            }

            // Sleep Session with stages
            let sleepStart = cal.date(byAdding: .hour, value: -8, to: morning) ?? morning
            let totalMins = 430.0 + Double((14 - dayOffset) % 5) * 14.0
            let deepMins = totalMins * 0.21
            let remMins = totalMins * 0.24
            let awakeMins = 18.0
            let coreMins = max(60, totalMins - deepMins - remMins - awakeMins)

            let t1 = sleepStart.addingTimeInterval(coreMins * 0.4 * 60)
            let t2 = t1.addingTimeInterval(deepMins * 60)
            let t3 = t2.addingTimeInterval(remMins * 60)
            let t4 = t3.addingTimeInterval(awakeMins * 60)
            let wake = t4.addingTimeInterval(coreMins * 0.6 * 60)

            sleepSessions.append(SleepSession(
                bedtime: sleepStart,
                wakeTime: wake,
                segments: [
                    SleepStageSegment(stage: .core, startDate: sleepStart, endDate: t1),
                    SleepStageSegment(stage: .deep, startDate: t1, endDate: t2),
                    SleepStageSegment(stage: .rem, startDate: t2, endDate: t3),
                    SleepStageSegment(stage: .awake, startDate: t3, endDate: t4),
                    SleepStageSegment(stage: .core, startDate: t4, endDate: wake)
                ],
                source: sampleSource,
                notes: "Educational sample sleep architecture"
            ))

            // Workouts (every 2 days)
            if dayOffset % 2 == 0 {
                let kinds: [WorkoutKind] = [.running, .strength, .cycling, .hiit, .yoga, .walking, .rowing]
                let kind = kinds[dayOffset % kinds.count]
                workouts.append(WorkoutRecord(
                    kind: kind,
                    startDate: afternoon,
                    durationSeconds: Double(30 + (dayOffset % 4) * 10) * 60,
                    distanceMeters: (kind == .running || kind == .cycling || kind == .walking) ? Double(4200 + dayOffset * 150) : nil,
                    activeCalories: 320 + Double(dayOffset % 4) * 65,
                    averageHeartRate: 136 + Double(dayOffset % 5) * 4,
                    maxHeartRate: 168 + Double(dayOffset % 4) * 3,
                    notes: "Educational sample session",
                    source: sampleSource
                ))
            }

            // Hydration & Nutrition
            hydration.append(HydrationEntry(timestamp: morning, milliliters: 600, beverageType: "Water", source: sampleSource))
            hydration.append(HydrationEntry(timestamp: afternoon, milliliters: 850, beverageType: "Water", source: sampleSource))
            hydration.append(HydrationEntry(timestamp: evening, milliliters: 700, beverageType: "Herbal Tea", source: sampleSource))

            if dayOffset <= 3 {
                nutrition.append(NutritionEntry(name: "Oats, Berries & Chia Bowl", mealKind: .breakfast, timestamp: morning, calories: 440, proteinGrams: 18, carbsGrams: 62, fatGrams: 13, fiberGrams: 11, sodiumMg: 140, sugarGrams: 14, source: sampleSource))
                nutrition.append(NutritionEntry(name: "Grilled Salmon & Quinoa Greens", mealKind: .lunch, timestamp: afternoon, calories: 640, proteinGrams: 44, carbsGrams: 48, fatGrams: 28, fiberGrams: 8, sodiumMg: 480, sugarGrams: 5, source: sampleSource))
                nutrition.append(NutritionEntry(name: "Roasted Chicken & Vegetables", mealKind: .dinner, timestamp: evening, calories: 580, proteinGrams: 48, carbsGrams: 36, fatGrams: 22, fiberGrams: 9, sodiumMg: 520, sugarGrams: 6, source: sampleSource))
            }

            // Mental Wellness
            moodEntries.append(MoodJournalEntry(
                timestamp: evening,
                moodScore: 7 + (dayOffset % 3),
                energyScore: 6 + (dayOffset % 4),
                stressScore: 3 + (dayOffset % 3),
                mindfulMinutes: 10 + (dayOffset % 3) * 5,
                emotions: dayOffset % 2 == 0 ? ["Calm", "Focused"] : ["Energized", "Grateful"],
                title: "Evening Reflection (Sample)",
                body: "Educational sample wellness journal entry illustrating mood, energy, and stress tracking.",
                source: sampleSource
            ))
        }

        // Clinical Lab Panels
        let lipidPanel = LabPanel(
            panelName: "Comprehensive Lipid & Metabolic Panel",
            labFacility: "Sample Reference Diagnostics",
            orderingProvider: "Dr. Elena Vance, MD",
            collectedAt: cal.date(byAdding: .day, value: -12, to: referenceDate) ?? referenceDate,
            reportedAt: cal.date(byAdding: .day, value: -11, to: referenceDate) ?? referenceDate,
            biomarkers: [
                LabBiomarker(name: "Fasting Glucose", loincCode: "1558-6", value: 89, unit: "mg/dL", referenceLow: 70, referenceHigh: 99, criticalLow: 50, criticalHigh: 400),
                LabBiomarker(name: "HbA1c", loincCode: "4548-4", value: 5.2, unit: "%", referenceLow: 4.0, referenceHigh: 5.6),
                LabBiomarker(name: "LDL Cholesterol", loincCode: "2089-1", value: 108, unit: "mg/dL", referenceLow: 0, referenceHigh: 99, notes: "Slightly above optimal target"),
                LabBiomarker(name: "HDL Cholesterol", loincCode: "2085-9", value: 64, unit: "mg/dL", referenceLow: 40, referenceHigh: 120),
                LabBiomarker(name: "Triglycerides", loincCode: "2571-8", value: 86, unit: "mg/dL", referenceLow: 0, referenceHigh: 149),
                LabBiomarker(name: "Vitamin D (25-OH)", loincCode: "1989-3", value: 27, unit: "ng/mL", referenceLow: 30, referenceHigh: 100, notes: "Mildly insufficient")
            ],
            notes: "Educational sample lab report",
            source: sampleSource
        )

        let cbcPanel = LabPanel(
            panelName: "Complete Blood Count (CBC)",
            labFacility: "Sample Reference Diagnostics",
            orderingProvider: "Dr. Elena Vance, MD",
            collectedAt: cal.date(byAdding: .day, value: -45, to: referenceDate) ?? referenceDate,
            reportedAt: cal.date(byAdding: .day, value: -44, to: referenceDate) ?? referenceDate,
            biomarkers: [
                LabBiomarker(name: "Hemoglobin", loincCode: "718-7", value: 14.6, unit: "g/dL", referenceLow: 13.5, referenceHigh: 17.5, criticalLow: 7.0, criticalHigh: 20.0),
                LabBiomarker(name: "WBC", loincCode: "6690-2", value: 6.1, unit: "K/uL", referenceLow: 4.0, referenceHigh: 11.0),
                LabBiomarker(name: "Platelets", loincCode: "777-3", value: 242, unit: "K/uL", referenceLow: 150, referenceHigh: 400),
                LabBiomarker(name: "TSH", loincCode: "3016-3", value: 1.85, unit: "mIU/L", referenceLow: 0.4, referenceHigh: 4.0)
            ],
            notes: "Educational sample CBC",
            source: sampleSource
        )

        // Medications & Dose Logs
        let medVitD = MedicationItem(
            name: "Vitamin D3 (Educational Sample)",
            dosage: "2000 IU",
            route: .oral,
            frequency: .onceDaily,
            scheduleTimes: [ScheduledClockTime(hour: 8, minute: 0)],
            prescriber: "Dr. Elena Vance, MD",
            pharmacy: "Local Sample Pharmacy",
            refillsRemaining: 3,
            pillsRemaining: 42,
            startDate: cal.date(byAdding: .day, value: -30, to: referenceDate) ?? referenceDate,
            isActive: true,
            isCriticalForEmergency: false,
            instructions: "Take with morning meal containing healthy fats.",
            source: sampleSource
        )
        let medOmega = MedicationItem(
            name: "Omega-3 EPA/DHA (Educational Sample)",
            dosage: "1000 mg",
            route: .oral,
            frequency: .onceDaily,
            scheduleTimes: [ScheduledClockTime(hour: 19, minute: 30)],
            prescriber: "Dr. Elena Vance, MD",
            pharmacy: "Local Sample Pharmacy",
            refillsRemaining: 2,
            pillsRemaining: 6,
            startDate: cal.date(byAdding: .day, value: -20, to: referenceDate) ?? referenceDate,
            isActive: true,
            isCriticalForEmergency: false,
            instructions: "Take with evening meal.",
            source: sampleSource
        )

        var doseLogs: [MedicationDoseLog] = []
        for dayOffset in 0..<7 {
            if let d = cal.date(byAdding: .day, value: -dayOffset, to: referenceDate) {
                doseLogs.append(MedicationDoseLog(medicationID: medVitD.id, medicationName: medVitD.name, scheduledTime: d, loggedTime: d, status: .taken))
                if dayOffset != 2 {
                    doseLogs.append(MedicationDoseLog(medicationID: medOmega.id, medicationName: medOmega.name, scheduledTime: d, loggedTime: d, status: .taken))
                }
            }
        }

        // Records, Allergies, Immunizations, Providers, Appointments, Goals, ICE
        let records = [
            MedicalRecord(
                title: "Annual Preventive Physical Summary (Sample)",
                category: .visitSummary,
                providerName: "Dr. Elena Vance, MD",
                facilityName: "Metro Integrative Health Clinic",
                recordDate: cal.date(byAdding: .day, value: -14, to: referenceDate) ?? referenceDate,
                summary: "Preventive wellness exam completed. Cardiovascular and respiratory auscultation unremarkable. Recommended Vitamin D follow-up in 90 days.",
                tags: ["Annual", "Preventive", "Sample"],
                source: sampleSource
            )
        ]

        let allergies = [
            AllergyRecord(substance: "Penicillin (Sample)", category: .medication, severity: .severe, reaction: "Hives and facial swelling", notes: "Educational sample allergy entry", source: sampleSource),
            AllergyRecord(substance: "Seasonal Birch Pollen (Sample)", category: .environmental, severity: .mild, reaction: "Allergic rhinitis", source: sampleSource)
        ]

        let immunizations = [
            ImmunizationRecord(vaccineName: "Influenza Quadrivalent (Sample)", cvxCode: "150", lotNumber: "SMP-2026A", doseNumber: 1, administeredDate: cal.date(byAdding: .month, value: -2, to: referenceDate) ?? referenceDate, nextDueDate: cal.date(byAdding: .month, value: 10, to: referenceDate), provider: "Metro Clinic", site: "Left Deltoid", source: sampleSource),
            ImmunizationRecord(vaccineName: "Tdap Booster (Sample)", cvxCode: "115", lotNumber: "SMP-2023T", doseNumber: 1, administeredDate: cal.date(byAdding: .year, value: -3, to: referenceDate) ?? referenceDate, nextDueDate: cal.date(byAdding: .year, value: 7, to: referenceDate), provider: "Primary Care", site: "Left Deltoid", source: sampleSource)
        ]

        let provider = CareProvider(
            name: "Dr. Elena Vance, MD",
            specialty: "Internal Medicine",
            clinicName: "Metro Integrative Health Clinic",
            phone: "(555) 010-2040",
            address: "100 Health Plaza, Suite 400",
            portalURL: "https://example.org/patient-portal",
            notes: "Educational sample provider"
        )

        let appointments = [
            AppointmentItem(
                title: "Quarterly Lipid & Vitamin D Follow-Up (Sample)",
                providerID: provider.id,
                providerName: provider.name,
                specialty: provider.specialty,
                location: provider.clinicName,
                date: cal.date(byAdding: .day, value: 9, to: referenceDate) ?? referenceDate,
                durationMinutes: 30,
                preparationChecklist: [
                    ChecklistItem(text: "Fast 10 hours prior to blood draw", isCompleted: false),
                    ChecklistItem(text: "Bring recent home blood pressure log", isCompleted: true)
                ],
                source: sampleSource
            )
        ]

        let goals = [
            HealthGoal(title: "Daily Step Target", domain: .steps, targetValue: 9000),
            HealthGoal(title: "Restorative Sleep Target", domain: .sleepHours, targetValue: 7.5),
            HealthGoal(title: "Daily Hydration Target", domain: .hydrationML, targetValue: 2500),
            HealthGoal(title: "Weekly Active Training", domain: .activeMinutes, targetValue: 150),
            HealthGoal(title: "Optimal Systolic Ceiling", domain: .systolicBP, targetValue: 120)
        ]

        let emergency = EmergencyMedicalProfile(
            fullName: "Alex Rivera (Educational Sample)",
            dateOfBirth: cal.date(from: DateComponents(year: 1990, month: 6, day: 15)),
            bloodType: "O+",
            organDonor: true,
            heightCM: 175,
            weightKG: 72,
            medicalConditions: ["Mild Seasonal Allergic Rhinitis (Sample)"],
            additionalCriticalNotes: "EDUCATIONAL SAMPLE PROFILE — Replace with your personal emergency information.",
            contacts: [
                EmergencyContact(name: "Jordan Rivera (Sample)", relationship: "Spouse", phone: "(555) 019-9988", isPrimary: true)
            ],
            primaryPhysician: provider.name,
            primaryPhysicianPhone: provider.phone
        )

        return HealthVaultSnapshot(
            hasCompletedOnboarding: true,
            educationalSampleEnabled: true,
            vitals: vitals,
            bloodPressureReadings: bpReadings,
            sleepSessions: sleepSessions,
            medicalRecords: records,
            labPanels: [lipidPanel, cbcPanel],
            medications: [medVitD, medOmega],
            medicationDoseLogs: doseLogs,
            allergies: allergies,
            immunizations: immunizations,
            providers: [provider],
            appointments: appointments,
            emergencyProfile: emergency,
            workouts: workouts,
            nutritionEntries: nutrition,
            hydrationEntries: hydration,
            moodEntries: moodEntries,
            goals: goals
        )
    }
}
