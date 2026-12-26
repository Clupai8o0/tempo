import SwiftUI
import TempoCore

/// Every bottom sheet in the app. There is one place that shows them, so a sheet can open another.
enum Sheet: Identifiable, Hashable {
    case move(String, MoveSheet.Purpose)
    case newMove
    case weekGoal
    case hurt
    case adjusted
    case rest
    case milestone(Milestone)
    case medal(MedalTrack)
    case receipt(LocalDay)
    case session(SessionRow)
    case fixSet(LoggedSet)
    case pickPlan(weekday: Int)
    case planLine(PlanLine)
    // The live workout
    /// Joins the workout or the plan at the end, or takes the place of one of the workout's moves.
    case addMove(replacing: Int? = nil)
    case swap(block: Int)
    case number(SetPosition, SetField)
    /// A move's own weight step and rest time.
    case movePrefs(String)
    /// The weights a move's machine can be set to.
    case machine(String)
    case shorthand(block: Int)
    case finish
    case leave
    // Food
    /// On an earlier food day, or today when nil.
    case logMeal(LocalDay?)
    #if FOOD_AI
    /// Calories from a photo or a few words.
    case readMeal(ReadStart, LocalDay?)
    #endif
    case meal(Meal)
    case weighIn
    case foodTarget
    /// The questions behind a suggested calorie number.
    case body
    // Progress pictures
    case addPicture
    case picture(ProgressPhoto)

    var id: Self { self }
}

enum SetField: Hashable {
    case weight, reps
}

struct SheetView: View {
    let sheet: Sheet

    var body: some View {
        switch sheet {
        case .move(let slug, let purpose):
            MoveSheet(slug: slug, purpose: purpose)
        case .newMove:
            NewMoveSheet()
        case .weekGoal:
            WeekGoalSheet()
        case .hurt:
            HurtSheet()
        case .adjusted:
            AdjustedSheet()
        case .rest:
            BreakSheet()
        case .milestone(let milestone):
            MilestoneSheet(milestone: milestone)
        case .medal(let track):
            MedalSheet(track: track)
        case .receipt(let week):
            ReceiptSheet(week: week)
        case .session(let session):
            SessionSheet(session: session)
        case .fixSet(let set):
            FixSetSheet(set: set)
        case .pickPlan(let weekday):
            PickPlanSheet(weekday: weekday)
        case .planLine(let line):
            PlanLineSheet(line: line)
        case .addMove(let block):
            AddMoveSheet(replacing: block)
        case .swap(let block):
            SwapSheet(block: block)
        case .number(let at, let field):
            NumberSheet(at: at, field: field)
        case .movePrefs(let slug):
            MovePrefsSheet(slug: slug)
        case .machine(let slug):
            MachineSheet(slug: slug)
        case .shorthand(let block):
            ShorthandSheet(block: block)
        case .finish:
            FinishSheet()
        case .leave:
            LeaveSheet()
        case .logMeal(let day):
            LogMealSheet(day: day)
        #if FOOD_AI
        case .readMeal(let start, let day):
            ReadMealSheet(start: start, day: day)
        #endif
        case .meal(let meal):
            MealSheet(meal: meal)
        case .weighIn:
            WeighInSheet()
        case .foodTarget:
            TargetSheet()
        case .body:
            BodySheet()
        case .addPicture:
            AddPictureSheet()
        case .picture(let photo):
            PictureSheet(photo: photo)
        }
    }
}
