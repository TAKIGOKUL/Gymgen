/// The owner sign-up walkthrough, as data. The setup screen renders these in
/// order; nothing about a field lives in the UI code.
library;

enum FieldKind { text, phone, email, url, photo, file, time, days, multi, plans, color, money }

class FieldSpec {
  final String id, label;
  final FieldKind kind;
  final bool required;
  final String hint;
  final List<String> options;
  const FieldSpec(this.id, this.label, this.kind, {this.required = false, this.hint = '', this.options = const []});
}

class StepSpec {
  final String title, blurb;
  final List<FieldSpec> fields;
  const StepSpec(this.title, this.blurb, this.fields);
}

/// Field ids, shared by the walkthrough and [AppState.createGym].
abstract final class F {
  static const gymName = 'gymName', area = 'area', ownerName = 'ownerName', ownerPhone = 'ownerPhone';
  static const partnerName = 'partnerName', partnerPhone = 'partnerPhone', deskPhone = 'deskPhone', email = 'email';
  static const maps = 'maps', instagram = 'instagram', proofKind = 'proofKind', proof = 'proof', photo = 'photo';
  static const opens = 'opens', closes = 'closes', openDays = 'openDays', machines = 'machines', facilities = 'facilities';
  static const plans = 'plans', entryFee = 'entryFee', upi = 'upi', accent = 'accent';
}

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const machineOptions = [
  'Treadmill',
  'Cross trainer',
  'Spin bike',
  'Rowing machine',
  'Squat rack',
  'Power rack',
  'Smith machine',
  'Bench press',
  'Leg press',
  'Cable crossover',
  'Lat pulldown',
  'Seated row',
  'Pec deck',
  'Leg extension',
  'Leg curl',
  'Hack squat',
  'Dumbbells',
  'Barbells & plates',
  'Kettlebells',
  'Pull-up bar',
  'Dip station',
  'Battle ropes',
];

const facilityOptions = [
  'Personal training',
  'Group classes',
  'Yoga',
  'Zumba',
  'CrossFit',
  'Steam room',
  'Sauna',
  'Showers',
  'Lockers',
  'Parking',
  'Air conditioning',
  'Diet consultation',
  'Supplements counter',
  'Ladies-only hours',
  'Wi-Fi',
];

const proofKinds = ['Property tax bill', 'Electricity bill (last month)'];

const accentOptions = ['Lime', 'Orange', 'Blue', 'Pink', 'Purple', 'Teal'];

const onboardingSteps = <StepSpec>[
  StepSpec('Your gym', 'What members will see on the gym card.', [
    FieldSpec(F.gymName, 'Gym name', FieldKind.text, required: true, hint: 'e.g. Iron Temple'),
    FieldSpec(F.area, 'Area / town', FieldKind.text, required: true, hint: 'e.g. Kakkanad, Kochi'),
    FieldSpec(F.photo, 'Profile photo', FieldKind.photo),
  ]),
  StepSpec('Owner & partners', 'Who runs the gym. A partner is optional.', [
    FieldSpec(F.ownerName, 'Owner name', FieldKind.text, required: true),
    FieldSpec(F.ownerPhone, 'Owner phone', FieldKind.phone, required: true),
    FieldSpec(F.partnerName, 'Partner name', FieldKind.text),
    FieldSpec(F.partnerPhone, 'Partner phone', FieldKind.phone),
  ]),
  StepSpec('Contact', 'How members and GymGen reach the gym.', [
    FieldSpec(F.deskPhone, 'Front desk phone', FieldKind.phone),
    FieldSpec(F.email, 'Email', FieldKind.email, required: true),
    FieldSpec(F.maps, 'Google Maps / Business profile URL', FieldKind.url, hint: 'https://maps.app.goo.gl/…'),
    FieldSpec(F.instagram, 'Instagram URL', FieldKind.url, hint: 'https://instagram.com/…'),
  ]),
  StepSpec('Proof of ownership', 'A bill in the gym\'s name from the past month. GymGen checks it before listing you.', [
    FieldSpec(F.proofKind, 'Document', FieldKind.multi, required: true, options: proofKinds),
    FieldSpec(F.proof, 'Photo of the bill', FieldKind.file, required: true),
  ]),
  StepSpec('Timings', 'Members see when you are open.', [
    FieldSpec(F.opens, 'Opens at', FieldKind.time, required: true),
    FieldSpec(F.closes, 'Closes at', FieldKind.time, required: true),
    FieldSpec(F.openDays, 'Open on', FieldKind.days, options: weekdays, hint: 'Tap a day to close it'),
  ]),
  StepSpec('Machines', 'Pick what your floor has.', [FieldSpec(F.machines, 'Workout machines', FieldKind.multi, options: machineOptions)]),
  StepSpec('Facilities', 'Anything else you offer.', [FieldSpec(F.facilities, 'Features', FieldKind.multi, options: facilityOptions)]),
  StepSpec('Membership plans', 'What members pay you. Add at least one.', [
    FieldSpec(F.plans, 'Plans', FieldKind.plans, required: true),
    FieldSpec(F.entryFee, 'Entry fee (one time, ₹)', FieldKind.money, hint: 'Paid once before joining. 0 for none'),
    FieldSpec(F.upi, 'UPI ID for fees', FieldKind.text, hint: 'gymname@upi'),
  ]),
  StepSpec('Customize', 'Your gym\'s colour in the app.', [FieldSpec(F.accent, 'Accent', FieldKind.color, options: accentOptions)]),
];

/// Single-choice fields: [FieldKind.multi] with these ids take one pick.
const singlePick = {F.proofKind, F.accent};

class GymgenTier {
  final String name, blurb;
  final int pricePerMonth;
  const GymgenTier(this.name, this.pricePerMonth, this.blurb);
}

const gymgenTiers = [
  GymgenTier('Starter', 499, 'Up to 100 members, desk check-in, fee reminders'),
  GymgenTier('Growth', 999, 'Up to 400 members, trainers, leagues, broadcasts'),
  GymgenTier('Pro', 1999, 'Unlimited members, multiple desks, shop listing'),
];
