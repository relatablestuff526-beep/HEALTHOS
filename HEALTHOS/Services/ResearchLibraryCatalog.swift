import Foundation

/// Curated offline evidence-based health & clinical reference library.
/// Educational reference only — not a substitute for professional medical diagnosis or treatment.
public enum ResearchLibraryCatalog {
    public static let articles: [ResearchArticle] = [
        ResearchArticle(
            id: "aha-bp-guidelines",
            title: "AHA / ACC Blood Pressure Classification & Home Monitoring",
            category: "Cardiovascular",
            summary: "Standardized blood pressure categories, Mean Arterial Pressure (MAP), and validated home cuff measurement technique.",
            keyTakeaways: [
                "Normal blood pressure is defined as <120 mmHg systolic AND <80 mmHg diastolic.",
                "Rest quietly seated for 5 minutes with feet flat and cuff supported at heart level before measuring.",
                "Consistent morning and evening averages over 7 days are far more informative than isolated single readings."
            ],
            sections: [
                ResearchSection(
                    heading: "Classification Thresholds",
                    content: "Normal: <120/<80 mmHg. Elevated: 120–129 and <80 mmHg. Stage 1 Hypertension: 130–139 or 80–89 mmHg. Stage 2 Hypertension: ≥140 or ≥90 mmHg. Hypertensive Crisis: >180 and/or >120 mmHg requires prompt clinical evaluation."
                ),
                ResearchSection(
                    heading: "Pulse Pressure & Mean Arterial Pressure",
                    content: "Pulse Pressure equals Systolic minus Diastolic (typically 30–50 mmHg). Mean Arterial Pressure (MAP ≈ DBP + (SBP − DBP)/3) reflects average perfusion pressure across the cardiac cycle (typical resting 70–100 mmHg)."
                )
            ],
            citation: "AHA/ACC Guideline for the Prevention, Detection, Evaluation, and Management of High Blood Pressure in Adults",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "hrv-autonomic-balance",
            title: "Heart Rate Variability (SDNN) & Autonomic Recovery",
            category: "Cardiovascular",
            summary: "How beat-to-beat timing variability reflects parasympathetic tone, recovery readiness, and training load.",
            keyTakeaways: [
                "HRV is highly individual; evaluate 7-day and 30-day personal baselines rather than population absolutes.",
                "Apple Watch reports SDNN (standard deviation of normal-to-normal intervals in milliseconds).",
                "Acute drops in HRV paired with elevated resting heart rate often accompany poor sleep, illness, or overreaching."
            ],
            sections: [
                ResearchSection(
                    heading: "Interpreting Trends",
                    content: "Because single HRV snapshots fluctuate with respiration and posture, HEALTHOS tracks multi-day rolling averages and z-score deviations against your own baseline."
                )
            ],
            citation: "Task Force of the European Society of Cardiology & NASPE — Heart Rate Variability Standards",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "sleep-architecture",
            title: "Sleep Architecture, Efficiency & Circadian Consistency",
            category: "Sleep Science",
            summary: "Understanding Core (N1/N2), Deep (N3 Slow-Wave), and REM sleep stages alongside sleep efficiency and debt.",
            keyTakeaways: [
                "Most adults require 7–9 hours of total sleep per night for cognitive and cardiometabolic health.",
                "Sleep efficiency ≥85% generally indicates consolidated restorative sleep.",
                "Consistent sleep and wake timing strengthens circadian alignment more reliably than weekend catch-up sleep."
            ],
            sections: [
                ResearchSection(
                    heading: "Stage Distribution",
                    content: "Deep (N3) sleep dominates the first half of the night and supports tissue repair and glymphatic clearance. REM sleep lengthens in the latter half of the night and supports memory consolidation and emotional regulation."
                )
            ],
            citation: "American Academy of Sleep Medicine (AASM) & Sleep Research Society Consensus Statement",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "clinical-lab-biomarkers",
            title: "Interpreting Clinical Lab Panels & Reference Intervals",
            category: "Laboratory Medicine",
            summary: "How reference ranges are derived, unit conversions (mg/dL vs mmol/L), and why longitudinal biomarker trajectories matter.",
            keyTakeaways: [
                "Standard reference intervals typically cover the central 95% of a healthy reference population.",
                "Fasting status, hydration, time of day, and assay lab methodology can shift values significantly.",
                "Tracking longitudinal trends (e.g., HbA1c, LDL-C, TSH, ferritin) with your physician provides clearer context than isolated results."
            ],
            sections: [
                ResearchSection(
                    heading: "International Units",
                    content: "US laboratories typically report glucose and lipids in mg/dL while many international labs use mmol/L. HEALTHOS includes built-in deterministic converters (glucose ÷ 18.0182, cholesterol ÷ 38.67)."
                )
            ],
            citation: "CLSI EP28-A3c — Defining, Establishing, and Verifying Reference Intervals in the Clinical Laboratory",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "who-niosh-hearing",
            title: "WHO & NIOSH Safe Sound Exposure Standards",
            category: "Hearing Health",
            summary: "The 85 dBA / 8-hour reference threshold and the logarithmic 3 dB exchange rule for protecting cochlear hair cells.",
            keyTakeaways: [
                "Under NIOSH guidelines, 85 dBA is the 8-hour recommended exposure limit (100% daily noise dose).",
                "Every +3 dBA increase doubles acoustic energy and halves safe exposure duration (88 dBA = 4h, 91 dBA = 2h, 94 dBA = 1h).",
                "Keeping personal headphone listening under 75 dBA minimizes cumulative noise-induced hearing risk."
            ],
            sections: [
                ResearchSection(
                    heading: "Logarithmic Dose Accumulation",
                    content: "Noise-induced hearing loss is cumulative and irreversible. Monitoring both ambient environmental sound and headphone volume helps preserve long-term auditory thresholds."
                )
            ],
            citation: "WHO-ITU Safe Listening Standards & NIOSH Criteria for a Recommended Standard: Occupational Noise Exposure",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "mobility-gait-longevity",
            title: "Walking Speed, Gait Asymmetry & Functional Longevity",
            category: "Mobility & Aging",
            summary: "Why clinicians refer to habitual walking speed as the 'sixth vital sign' and what gait symmetry reveals.",
            keyTakeaways: [
                "Habitual adult walking speed ≥1.2 m/s is associated with strong cardiorespiratory and neuromuscular reserve.",
                "Low walking asymmetry (<3%) and balanced double-support time (20–30%) indicate stable gait mechanics.",
                "Sudden changes in asymmetry or double-support time can signal musculoskeletal injury or balance changes."
            ],
            sections: [
                ResearchSection(
                    heading: "Passive iPhone & Apple Watch Telemetry",
                    content: "When authorized through HealthKit, iOS passively computes walking speed, step length, walking asymmetry, and double support percentage during level-ground walks."
                )
            ],
            citation: "Studenski et al., JAMA — Gait Speed and Survival in Older Adults",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "medication-adherence",
            title: "Medication Safety, Refill Continuity & Adherence",
            category: "Pharmacology",
            summary: "Best practices for maintaining an accurate medication list, avoiding refill gaps, and logging doses reliably.",
            keyTakeaways: [
                "Maintain an up-to-date list of all prescriptions, OTC medications, and supplements with exact dosages.",
                "Refill reminders triggered at ≤7 days of remaining supply reduce unintended therapy interruptions.",
                "Always verify potential drug-drug or drug-supplement interactions with a licensed pharmacist or prescriber."
            ],
            sections: [
                ResearchSection(
                    heading: "Privacy-Masked Reminders",
                    content: "HEALTHOS defaults to privacy-masked lock-screen notifications so medication names are never inadvertently exposed to bystanders."
                )
            ],
            citation: "WHO — Adherence to Long-Term Therapies: Evidence for Action",
            lastReviewed: "2026"
        ),
        ResearchArticle(
            id: "emergency-ice-preparedness",
            title: "Emergency Medical Profile (ICE) & Offline Preparedness",
            category: "Emergency Care",
            summary: "What critical clinical facts first responders need during an emergency and how to keep records accessible offline.",
            keyTakeaways: [
                "Include severe/anaphylactic allergies, critical daily medications (e.g., anticoagulants, insulin), and major diagnoses.",
                "Keep at least one primary emergency contact with direct phone number and relationship clearly listed.",
                "Periodically export and print or securely store an updated summary for travel or low-connectivity scenarios."
            ],
            sections: [
                ResearchSection(
                    heading: "Platform Note on Apple Medical ID",
                    content: "Because iOS does not expose a public API to read or write the system Apple Health Medical ID, HEALTHOS maintains an independent offline encrypted Emergency Medical Profile and recommends keeping Apple's Lock Screen Medical ID updated in parallel."
                )
            ],
            citation: "ACEP — Emergency Medical Information Preparedness Guidance",
            lastReviewed: "2026"
        )
    ]

    public static func search(_ query: String) -> [ResearchArticle] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return articles }
        return articles.filter {
            $0.title.lowercased().contains(trimmed) ||
            $0.category.lowercased().contains(trimmed) ||
            $0.summary.lowercased().contains(trimmed) ||
            $0.keyTakeaways.joined(separator: " ").lowercased().contains(trimmed) ||
            $0.sections.map { $0.heading + " " + $0.content }.joined(separator: " ").lowercased().contains(trimmed)
        }
    }
}
