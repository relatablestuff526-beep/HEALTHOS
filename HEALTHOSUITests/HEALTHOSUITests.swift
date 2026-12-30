import XCTest

final class HEALTHOSUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testOnboardingCleanLaunchAndEmptyStates() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-ephemeral"]
        app.launch()

        let startClean = app.buttons["onboardingStartCleanButton"]
        XCTAssertTrue(startClean.waitForExistence(timeout: 8), "Onboarding Start Clean button must appear")
        startClean.tap()

        XCTAssertTrue(app.navigationBars["HEALTHOS"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["loadSampleDemoButton"].waitForExistence(timeout: 5))
    }

    func testPrimaryTabsNavigationAndCoreRecordWorkflows() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-ephemeral", "--uitest-sample-data"]
        app.launch()

        // 1. Dashboard loads with sample data & quick hydration button works
        XCTAssertTrue(app.navigationBars["HEALTHOS"].waitForExistence(timeout: 8))
        let waterBtn = app.buttons["quickAddWaterButton"]
        XCTAssertTrue(waterBtn.waitForExistence(timeout: 5))
        waterBtn.tap()

        // 2. Dashboard Customization sheet opens and saves
        let customBtn = app.buttons["dashboardCustomizeButton"]
        XCTAssertTrue(customBtn.waitForExistence(timeout: 5))
        customBtn.tap()
        let saveCustom = app.buttons["saveCustomizationButton"]
        XCTAssertTrue(saveCustom.waitForExistence(timeout: 5))
        saveCustom.tap()

        // 3. Vitals tab -> Blood Pressure -> Add reading
        app.tabBars.buttons["Vitals"].tap()
        let bpLink = app.buttons["vitals_bp_link"]
        XCTAssertTrue(bpLink.waitForExistence(timeout: 5))
        bpLink.tap()
        XCTAssertTrue(app.navigationBars["Blood Pressure"].waitForExistence(timeout: 5))
        app.buttons["addBloodPressureButton"].tap()
        XCTAssertTrue(app.buttons["saveBloodPressureButton"].waitForExistence(timeout: 5))
        app.buttons["saveBloodPressureButton"].tap()

        // 4. Clinical tab -> Medical Records -> Add new record
        app.tabBars.buttons["Clinical"].tap()
        let recordsLink = app.buttons["clinical_records_link"]
        XCTAssertTrue(recordsLink.waitForExistence(timeout: 5))
        recordsLink.tap()
        XCTAssertTrue(app.navigationBars["Medical Records"].waitForExistence(timeout: 5))
        app.buttons["addMedicalRecordButton"].tap()
        let titleField = app.textFields["recordTitleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Cardiology Checkup")
        app.buttons["saveMedicalRecordButton"].tap()
        let createdRecord = app.staticTexts["Cardiology Checkup"]
        if !createdRecord.waitForExistence(timeout: 5) {
            app.swipeUp()
        }
        XCTAssertTrue(createdRecord.waitForExistence(timeout: 5))

        // 5. Wellness tab -> Health Goals
        app.tabBars.buttons["Wellness"].tap()
        let goalsLink = app.buttons["wellness_goals_link"]
        XCTAssertTrue(goalsLink.waitForExistence(timeout: 5))
        goalsLink.tap()
        XCTAssertTrue(app.navigationBars["Health Goals"].waitForExistence(timeout: 5))

        // 6. Insights tab -> Privacy & Security
        app.tabBars.buttons["Insights"].tap()
        let privacyLink = app.buttons["insights_privacy_link"]
        if !privacyLink.waitForExistence(timeout: 3) {
            app.swipeUp()
        }
        XCTAssertTrue(privacyLink.waitForExistence(timeout: 5))
        privacyLink.tap()
        XCTAssertTrue(app.navigationBars["Privacy & Security"].waitForExistence(timeout: 5))
    }
}
