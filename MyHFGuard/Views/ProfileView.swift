import SwiftUI

struct ProfileView: View {
    @Environment(SessionStore.self) private var sessionStore
    @State private var model: ProfileModel
    @State private var password: PasswordChangeModel
    @State private var isConfirming = false
    @State private var isConfirmingSignOut = false
    @State private var isChoosingDate = false
    @State private var isSubmitted = false
    @FocusState private var focus: ProfileForm.Field?
    @FocusState private var isEditingMedication: Bool
    /// True before the first submission, when the rest of the app is not open yet.
    let isFirstTime: Bool

    init(client: SupabaseClient, session: PatientSession, isFirstTime: Bool) {
        _model = State(initialValue: ProfileModel(client: client, session: session))
        _password = State(initialValue: PasswordChangeModel(client: client))
        self.isFirstTime = isFirstTime
    }

    var body: some View {
        // A ZStack keeps its identity, so changing page does not cancel the loading task.
        ZStack {
            switch model.loadState {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let text):
                VStack(spacing: 16) {
                    Text(text.text).multilineTextAlignment(.center)
                    Button(tr("Retry", "Cuba Lagi", "重试", "மீண்டும் முயற்சிக்கவும்")) { Task { await model.retry() } }
                        .buttonStyle(PrimaryButtonStyle())
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded:
                content
            }
        }
        .background(AppColors.background)
        .navigationTitle(isFirstTime
            ? tr("Complete Your Profile", "Lengkapkan Profil Anda", "完成您的个人资料", "என் சுயவிவரம்")
            : tr("My Profile", "Profil Saya", "我的个人资料", "என் சுயவிவரம்"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { LanguageMenu() }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(tr("Done", "Selesai", "完成", "முடிந்தது")) { focus = nil; isEditingMedication = false }
            }
        }
        .task { await model.load() }
        .overlay {
            if model.isSaving {
                SavingOverlay(text: model.isLocked
                    ? tr("Saving medication...", "Menyimpan ubat...", "正在保存药物……", "மருந்துகள் சேமிக்கப்படுகின்றன...")
                    : tr("Saving profile...", "Menyimpan profil...", "正在保存个人资料……", "சுயவிவரம் சேமிக்கப்படுகிறது..."))
            } else if password.isSaving {
                SavingOverlay(text: tr("Updating password...", "Mengemas kini kata laluan...", "正在更新密码……", "கடவுச்சொல் புதுப்பிக்கப்படுகிறது..."))
            }
        }
        .navigationBarBackButtonHidden(model.isSaving || password.isSaving)
    }

    private var content: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !isFirstTime { CoinCard(coins: model.coins) }
                    lockNotice
                    personalSection
                    baselineSection
                    medicationSection
                    if let message = model.message { MessageBox(text: message.text.text, isError: message.isError).id("message") }
                    saveButton
                    if isFirstTime {
                        Button(tr("Sign out and use another account", "Log keluar dan gunakan akaun lain", "退出并使用其他账户", "வெளியேறி வேறு கணக்கைப் பயன்படுத்தவும்")) { Task { await sessionStore.signOut() } }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    } else {
                        PasswordChangeCard(model: password)
                        Button(tr("Sign Out", "Log Keluar", "退出登录", "வெளியேறு"), role: .destructive) { isConfirmingSignOut = true }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await model.load() }
            // Bring the field that must be fixed into view.
            .onChange(of: model.problem) { _, problem in
                if let problem { withAnimation { scroll.scrollTo(problem.field, anchor: .center) } }
            }
            .onChange(of: model.message) { _, message in
                if message != nil { withAnimation { scroll.scrollTo("message", anchor: .center) } }
            }
        }
        .alert(tr("Sign Out", "Log Keluar", "退出登录", "வெளியேறு"), isPresented: $isConfirmingSignOut) {
            Button(tr("Sign Out", "Log Keluar", "退出登录", "வெளியேறு"), role: .destructive) { Task { await sessionStore.signOut() } }
            Button(tr("Cancel", "Batal", "取消", "ரத்து செய்"), role: .cancel) {}
        } message: {
            Text(tr("Are you sure you want to sign out?", "Adakah anda pasti mahu log keluar?", "您确定要退出登录吗？", "நிச்சயமாக வெளியேற விரும்புகிறீர்களா?"))
        }
        .sheet(isPresented: $isChoosingDate) {
            BirthDatePicker(selected: model.form.birthDate) {
                model.form.birthDate = $0
                model.edited(.birthDate)
            }
        }
        .alert(tr("Submit and lock profile?", "Hantar dan kunci profil?", "提交并锁定个人资料？", "சுயவிவரத்தை சமர்ப்பித்து பூட்டவா?"), isPresented: $isConfirming) {
            Button(tr("Confirm and submit", "Sahkan dan hantar", "确认并提交", "உறுதிசெய்து சமர்ப்பிக்கவும்")) {
                Task { if await model.submit() { isSubmitted = true } }
            }
            Button(tr("Check again", "Semak semula", "再次检查", "மீண்டும் சரிபார்க்கவும்"), role: .cancel) {}
        } message: {
            Text(tr("Please check every detail carefully. After submission, your personal information and health baseline cannot be edited. Contact the administrator if a correction is needed.", "Sila semak setiap maklumat dengan teliti. Selepas dihantar, maklumat peribadi dan baseline kesihatan tidak boleh diedit. Hubungi pentadbir jika pembetulan diperlukan.", "请仔细检查所有资料。提交后，个人信息和健康基线将无法编辑。如需更正，请联系管理员。", "ஒவ்வொரு விவரத்தையும் கவனமாக சரிபார்க்கவும். சமர்ப்பித்த பிறகு தனிப்பட்ட தகவல்களையும் உடல்நல அடிப்படையையும் திருத்த முடியாது. திருத்தம் தேவைப்பட்டால் நிர்வாகியை அணுகவும்."))
        }
        .alert(tr("Profile saved", "Profil disimpan", "个人资料已保存", "சுயவிவரம் சேமிக்கப்பட்டது"), isPresented: $isSubmitted) {
            Button(tr("OK", "OK", "确定", "சரி")) {
                if isFirstTime { sessionStore.profileCompleted() } else { Task { await model.load() } }
            }
        } message: {
            Text(tr("Profile submitted and locked successfully.", "Profil berjaya dihantar dan dikunci.", "个人资料已成功提交并锁定。", "சுயவிவரம் வெற்றிகரமாக சமர்ப்பிக்கப்பட்டு பூட்டப்பட்டது."))
        }
    }

    // MARK: Sections

    private var lockNotice: some View {
        let locked = model.isLocked
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: locked ? "lock.fill" : "info.circle.fill").foregroundStyle(locked ? AppColors.success : AppColors.notice)
            Text(locked
                ? tr("Your personal information and health baseline are locked after submission. Contact the administrator for corrections. Current medication can still be updated.", "Maklumat peribadi dan baseline kesihatan dikunci selepas dihantar. Hubungi pentadbir untuk pembetulan. Ubat semasa masih boleh dikemas kini.", "提交后，您的个人信息和健康基线已锁定。如需更正，请联系管理员。目前药物仍可更新。", "சமர்ப்பித்த பிறகு தனிப்பட்ட தகவல்களும் உடல்நல அடிப்படையும் பூட்டப்பட்டுள்ளன. திருத்தத்திற்கு நிர்வாகியை அணுகவும். தற்போதைய மருந்துகளை மட்டும் புதுப்பிக்கலாம்.")
                : tr("Complete every required field before using the app. Your personal information and health baseline will be locked after the first successful submission.", "Lengkapkan semua ruangan wajib sebelum menggunakan aplikasi. Maklumat peribadi dan baseline kesihatan akan dikunci selepas penghantaran pertama berjaya.", "使用应用程序前，请填写所有必填项。首次成功提交后，个人信息和健康基线将被锁定。", "செயலியைப் பயன்படுத்துவதற்கு முன் அனைத்து கட்டாயப் புலங்களையும் நிரப்பவும். முதல் வெற்றிகரமான சமர்ப்பிப்புக்குப் பிறகு தனிப்பட்ட தகவல்களும் உடல்நல அடிப்படையும் பூட்டப்படும்."))
                .font(.subheadline)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.black) // the box is light in dark mode too
        .background(locked ? AppColors.successBackground : AppColors.noticeBackground, in: .rect(cornerRadius: 16))
    }

    private func sectionTitle(_ text: String, _ icon: String) -> some View {
        Label(text, systemImage: icon).font(.headline).foregroundStyle(AppColors.primary).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var personalSection: some View {
        sectionTitle(tr("Personal Information", "Maklumat Peribadi", "个人信息", "தனிப்பட்ட தகவல்"), "person.fill")
        Text(tr("User ID", "ID Pengguna", "用户 ID", "பயனர் ID") + ": " + model.session.assignedUserId).fontWeight(.semibold)
        input(.name, tr("Nickname *", "Nama Panggilan *", "昵称 *", "புனைப்பெயர் *"), text: binding(.name, \.name) { $0 })
        birthDateField
        input(.ic, tr("IC / Identification Number *", "No. IC / Pengenalan *", "身份证号码 *", "அடையாள அட்டை எண் *"),
              placeholder: "850312-14-5678", keyboard: .numberPad,
              // After locking, show only the last 4 digits.
              text: Binding(get: { model.isLocked ? MalaysianIC.masked(model.form.ic) : model.form.ic }, set: { model.typedIC($0) }))
    }

    private var birthDateField: some View {
        let label = tr("Date of Birth *", "Tarikh Lahir *", "出生日期 *", "பிறந்த தேதி *")
        let birthDate = model.form.birthDate
        // Older locked profiles have only the age.
        let age = birthDate?.age() ?? (model.isLocked ? model.profile?.age : nil)
        return VStack(alignment: .leading, spacing: 6) {
            FormField(label: label, problem: model.problemText(.birthDate), isLocked: model.isLocked) {
                Button { focus = nil; isChoosingDate = true } label: {
                    HStack {
                        Text(birthDate?.formatted(in: LanguageStore.shared.current)
                            ?? (model.isLocked ? "-" : tr("Tap to choose", "Ketik untuk memilih", "点击选择", "தேர்ந்தெடுக்கத் தட்டவும்")))
                        Spacer()
                        Image(systemName: "calendar")
                    }
                    .foregroundStyle(model.isLocked || birthDate == nil ? .secondary : .primary)
                    .frame(minHeight: 50)
                    .contentShape(.rect)
                }
                .disabled(model.isLocked)
                .accessibilityLabel(label)
                .accessibilityValue(birthDate?.formatted(in: LanguageStore.shared.current) ?? "")
            }
            if let age { Text(tr("Age", "Umur", "年龄", "வயது") + ": \(age)") }
        }
        .id(ProfileForm.Field.birthDate)
    }

    @ViewBuilder private var baselineSection: some View {
        sectionTitle(tr("Health Baseline", "Baseline Kesihatan", "健康基线", "உடல்நல அடிப்படை"), "heart.fill")
        HStack(alignment: .top, spacing: 10) {
            input(.systolic, "SYS (mmHg) *", keyboard: .numberPad, text: binding(.systolic, \.systolic, ProfileForm.digits))
            input(.diastolic, "DIA (mmHg) *", keyboard: .numberPad, text: binding(.diastolic, \.diastolic, ProfileForm.digits))
        }
        input(.heartRate, tr("Resting Heart Rate / Pulse *", "Kadar Jantung / Nadi Rehat *", "静息心率 / 脉搏 *", "ஓய்வு இதயத் துடிப்பு / நாடி *"),
              keyboard: .numberPad, text: binding(.heartRate, \.heartRate, ProfileForm.digits))
        HStack(alignment: .bottom, spacing: 10) {
            input(.dryWeight, tr("Dry Weight kg *", "Berat Kering kg *", "干体重 kg *", "உலர் எடை kg *"), keyboard: .decimalPad, text: binding(.dryWeight, \.dryWeight, ProfileForm.decimal))
            input(.height, tr("Height cm *", "Tinggi cm *", "身高 cm *", "உயரம் cm *"), keyboard: .decimalPad, text: binding(.height, \.height, ProfileForm.decimal))
        }
        Text(verbatim: "BMI: " + (model.form.bmi.map { String(format: "%.2f", $0) } ?? "--")).fontWeight(.bold)
    }

    @ViewBuilder private var medicationSection: some View {
        sectionTitle(tr("Current Medication", "Ubat Semasa", "目前药物", "தற்போதைய மருந்துகள்"), "pills.fill")
        let label = tr("Current medication (optional)", "Ubat semasa (pilihan)", "目前药物（可选）", "தற்போதைய மருந்துகள் (விருப்பம்)")
        FormField(label: label) {
            TextField(tr("None recorded", "Tiada rekod", "没有记录", "பதிவு இல்லை"), text: $model.form.medication, axis: .vertical)
                .lineLimit(3...10)
                .autocorrectionDisabled()
                .padding(.vertical, 10)
                .focused($isEditingMedication)
                .accessibilityLabel(label)
        }
        Text(tr("One medicine per line: name | dose | noon, night or both. Example: Medicine | 10 mg | night. Medicines without a time use noon.", "Satu ubat setiap baris: nama | dos | tengah hari, malam atau tengah hari dan malam. Contoh: Ubat | 10 mg | malam. Tanpa masa menggunakan tengah hari.", "每行一种药：名称 | 剂量 | 中午、晚上 或 中午和晚上。例如：药名 | 10 mg | 晚上。没有填写时间时默认为中午。", "ஒவ்வொரு வரியிலும்: பெயர் | அளவு | மதியம், இரவு அல்லது மதியம் மற்றும் இரவு. எடுத்துக்காட்டு: மருந்து | 10 mg | இரவு. நேரம் இல்லையெனில் மதியம் பயன்படுத்தப்படும்."))
            .font(.footnote).foregroundStyle(.secondary)
    }

    private var saveButton: some View {
        Button(model.isLocked
            ? tr("Save Current Medication", "Simpan Ubat Semasa", "保存目前药物", "தற்போதைய மருந்துகளைச் சேமிக்கவும்")
            : tr("Submit and Lock Profile", "Hantar dan Kunci Profil", "提交并锁定个人资料", "சுயவிவரத்தை சமர்ப்பித்து பூட்டவும்")) {
            focus = nil
            isEditingMedication = false
            if model.isLocked {
                Task { await model.saveMedication() }
            } else if model.check() {
                isConfirming = true
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(model.isSaving)
    }

    // MARK: Inputs

    private func binding(_ field: ProfileForm.Field, _ path: WritableKeyPath<ProfileForm, String>, _ clean: @escaping (String) -> String) -> Binding<String> {
        Binding(get: { model.form[keyPath: path] }, set: { typed in
            let value = clean(typed)
            guard value != model.form[keyPath: path] else { return }
            model.form[keyPath: path] = value
            model.edited(field)
        })
    }

    private func input(_ field: ProfileForm.Field, _ label: String, placeholder: String = "", keyboard: UIKeyboardType = .default, text: Binding<String>) -> some View {
        FormField(label: label, problem: model.problemText(field), isLocked: model.isLocked) {
            TextField(placeholder, text: text)
                .keyboardType(keyboard)
                .autocorrectionDisabled()
                .focused($focus, equals: field)
                .disabled(model.isLocked)
                .foregroundStyle(model.isLocked ? .secondary : .primary)
                .accessibilityLabel(label)
        }
        .id(field)
    }
}

/// Scrolling wheels for day, month and year; easier than a calendar for a date decades ago.
private struct BirthDatePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    let onChoose: (Day) -> Void

    init(selected: Day?, onChoose: @escaping (Day) -> Void) {
        let today = Day.today
        _date = State(initialValue: (selected ?? Day(year: today.year - 60, month: 1, day: 1)!).date)
        self.onChoose = onChoose
    }

    var body: some View {
        NavigationStack {
            DatePicker("", selection: $date, in: Day(year: Day.today.year - 120, month: 1, day: 1)!.date...Day.today.date, displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.calendar, Day.malaysia)
                .environment(\.timeZone, Day.malaysia.timeZone)
                .environment(\.locale, LanguageStore.shared.current.locale)
                .navigationTitle(tr("Date of Birth", "Tarikh Lahir", "出生日期", "பிறந்த தேதி"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "Batal", "取消", "ரத்து")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(tr("OK", "OK", "确定", "சரி")) { onChoose(Day(date)); dismiss() }
                    }
                }
        }
        .presentationDetents([.height(340)])
    }
}

private struct PasswordChangeCard: View {
    @Bindable var model: PasswordChangeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(tr("Change Password", "Tukar Kata Laluan", "更改密码", "கடவுச்சொல்லை மாற்றவும்"), systemImage: "key.fill").font(.title3.bold())
            Text(tr("Enter your current password before choosing a new password.", "Masukkan kata laluan semasa sebelum memilih kata laluan baharu.", "选择新密码前，请先输入当前密码。", "புதிய கடவுச்சொல்லைத் தேர்ந்தெடுப்பதற்கு முன் தற்போதைய கடவுச்சொல்லை உள்ளிடுங்கள்."))
                .font(.subheadline).foregroundStyle(.secondary)
            field(tr("Current Password", "Kata Laluan Semasa", "当前密码", "தற்போதைய கடவுச்சொல்"), $model.current, .password)
            field(tr("New Password (at least 8 characters)", "Kata Laluan Baharu (sekurang-kurangnya 8 aksara)", "新密码（至少8个字符）", "புதிய கடவுச்சொல் (குறைந்தது 8 எழுத்துகள்)"), $model.new, .newPassword)
            field(tr("Confirm New Password", "Sahkan Kata Laluan Baharu", "确认新密码", "புதிய கடவுச்சொல்லை உறுதிப்படுத்தவும்"), $model.confirm, .newPassword)
            if let message = model.message { MessageBox(text: message.text.text, isError: message.isError) }
            Button(tr("Change Password", "Tukar Kata Laluan", "更改密码", "கடவுச்சொல்லை மாற்றவும்")) { Task { await model.save() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isSaving)
        }
        .padding(16)
        .background(Color(.systemBackground), in: .rect(cornerRadius: 18))
    }

    private func field(_ label: String, _ text: Binding<String>, _ type: UITextContentType) -> some View {
        FormField(label: label) {
            PasswordInput(label: label, text: text, contentType: type, placeholder: "")
                .onChange(of: text.wrappedValue) { _, value in if !value.isEmpty { model.edited() } }
        }
    }
}
