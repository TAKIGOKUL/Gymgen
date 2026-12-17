/// The owner sign-up walkthrough, as data. The setup screen renders these in
/// order; nothing about a field lives in the UI code.
library;

enum FieldKind { text, phone, email, url, photo, file, time, hours, days, multi, plans, money }

typedef OptionCategory = ({String title, List<String> items});

class FieldSpec {
  final String id, label;
  final FieldKind kind;
  final bool required;
  final String hint;
  final List<String> options;
  final List<OptionCategory> categories;
  const FieldSpec(
    this.id,
    this.label,
    this.kind, {
    this.required = false,
    this.hint = '',
    this.options = const [],
    this.categories = const [],
  });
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
  static const plans = 'plans', entryFee = 'entryFee', upi = 'upi';
  /// Opening hours: [opens]/[closes] are the morning shift when [shifts] is '1'.
  static const hours = 'hours', shifts = 'shifts', pmOpens = 'pmOpens', pmCloses = 'pmCloses';
  static const weekend = 'weekend', weOpens = 'weOpens', weCloses = 'weCloses';
}

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const List<OptionCategory> machineCategories = [
  (
    title: 'Cardio',
    items: ['Treadmill', 'Cross trainer / Elliptical', 'Spin / Stationary bike', 'Rowing machine', 'Stair climber', 'Air / Assault bike'],
  ),
  (
    title: 'Free weights',
    items: ['Dumbbells', 'Barbells & weight plates', 'EZ curl bar', 'Kettlebells', 'Adjustable benches', 'Preacher curl bench'],
  ),
  (
    title: 'Racks & plate-loaded',
    items: ['Squat rack', 'Power rack', 'Smith machine', 'Bench press station', 'Leg press', 'Hack squat', 'Calf raise machine'],
  ),
  (
    title: 'Cable & pulley',
    items: ['Cable crossover', 'Lat pulldown', 'Seated cable row', 'Tricep pushdown station'],
  ),
  (
    title: 'Pin-loaded machines',
    items: [
      'Chest press machine',
      'Pec deck / Fly',
      'Shoulder press machine',
      'Leg extension',
      'Leg curl',
      'Hip abductor / adductor',
      'Ab crunch machine',
      'Back extension',
    ],
  ),
  (
    title: 'Bodyweight & functional',
    items: ['Pull-up bar', 'Dip station', 'Battle ropes', 'Plyo boxes', 'Resistance bands', 'Medicine balls', 'Yoga & stretch mats'],
  ),
];

final List<String> machineOptions = [for (final c in machineCategories) ...c.items];

const List<OptionCategory> facilityCategories = [
  (
    title: 'Training & classes',
    items: ['Personal training', 'Group classes', 'Yoga', 'Zumba', 'CrossFit / HIIT', 'Functional zone'],
  ),
  (
    title: 'Locker room & recovery',
    items: ['Lockers', 'Showers', 'Changing rooms', 'Steam room', 'Sauna', 'Ice bath / Recovery'],
  ),
  (
    title: 'Comfort & access',
    items: ['Air conditioning', 'Parking', 'Wi-Fi', 'RO drinking water', 'Ladies-only hours', '24/7 access'],
  ),
  (
    title: 'Nutrition & extras',
    items: ['Diet consultation', 'InBody / Body scan', 'Supplements counter', 'Protein bar / Cafe', 'Towel service'],
  ),
];

final List<String> facilityOptions = [for (final c in facilityCategories) ...c.items];

const proofKinds = ['Property tax bill', 'Electricity bill (last month)'];

const onboardingSteps = <StepSpec>[
  StepSpec('Your gym', 'What members will see on the gym card.', [
    FieldSpec(F.gymName, 'Gym name', FieldKind.text, required: true, hint: 'e.g. Iron Temple'),
    FieldSpec(F.area, 'Area / town', FieldKind.text, required: true, hint: 'e.g. Kakkanad, Kochi'),
    FieldSpec(F.photo, 'Profile photo', FieldKind.photo),
  ]),
  StepSpec('Owner & partners', 'Who runs the gym.', [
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
  StepSpec('Timings', 'Members see when you are open.', [
    FieldSpec(F.hours, 'Opening hours', FieldKind.hours, required: true),
    FieldSpec(F.openDays, 'Open days', FieldKind.days, required: true, options: weekdays, hint: 'Tap a day to mark it open or closed'),
  ]),
  StepSpec('Machines', 'Pick what your floor has.', [
    FieldSpec(F.machines, 'Workout machines', FieldKind.multi, categories: machineCategories),
  ]),
  StepSpec('Facilities', 'Anything else you offer.', [
    FieldSpec(F.facilities, 'Features', FieldKind.multi, categories: facilityCategories),
  ]),
  StepSpec('Membership plans', 'What members pay you. Add at least one.', [
    FieldSpec(F.plans, 'Plans', FieldKind.plans, required: true),
    FieldSpec(F.entryFee, 'Joining fee', FieldKind.money, hint: 'One-time, paid when a member joins'),
    FieldSpec(F.upi, 'UPI ID for fees', FieldKind.text, hint: 'gymname@upi'),
  ]),
];

/// Single-choice fields: [FieldKind.multi] with these ids take one pick.
const singlePick = {F.proofKind};

/// Ownership proof: asked from the owner dashboard after the gym is created,
/// not during sign-up.
const proofStep = StepSpec('Verify ownership', 'A bill in the gym\'s name from the past month. GymGen checks it before listing you.', [
  FieldSpec(F.proofKind, 'Document', FieldKind.multi, required: true, options: proofKinds),
  FieldSpec(F.proof, 'Photo of the bill', FieldKind.file, required: true),
]);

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
