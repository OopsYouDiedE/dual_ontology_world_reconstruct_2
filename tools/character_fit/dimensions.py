# Skin/hair, then half widths at chest, waist, pelvis, thigh, calf, upper arm.
PROFILES = {
    'detective': ('dca878','262329', 67,52,68,33,24,22),
    'hale': ('c48a55','272426', 85,66,83,46,31,31),
    'quer': ('e4ad80','292529', 57,42,74,38,23,17),
    'lucian': ('e3b487','483129', 66,53,69,32,23,21),
    'porter': ('b97c4e','302a28', 88,72,85,46,32,30),
    'student': ('dfae81','302827', 57,46,61,31,21,18),
    'conductor': ('da9b6e','322824', 64,51,77,38,24,21),
    'elder': ('d9a373','a39885', 72,71,88,45,26,24),
    'official': ('cd9467','71645a', 70,58,74,36,24,23),
}


class Measurements:
    """Body ratios and joint paths, usable in Blender and in the numerical tests."""
    def __init__(self, person):
        self.person = person
        self.__dict__.update(person)
        self.scale = self.height / (1000 * (self.foot - self.top))
        (self.skin, self.hair, self.chest, self.middle, self.seat,
         self.thigh, self.calf, self.bicep) = PROFILES[self.key]
        self.female = self.key in ('quer', 'conductor', 'elder')
        self.solid = self.key in ('hale', 'porter')
        self.old = self.key in ('official', 'elder', 'porter')
        self.h = self.chin-self.top
        self.arm = self.bicep
        self.s = self.shoulder[1]
        self.p = self.hip[1]
        self.k = self.knee[1]
        self.a = self.ankle[1]
        self.e = self.elbow[1]
        self.wr = self.wrist[1]
        self.neck = self.head*(.65 if self.solid else .48 if self.key in
                              ('detective','quer','lucian','student') else .55)
        self.shift = 16 if self.key=='elder' else 6
        # Torso waist and waistband deliberately use different landmarks.
        self.mid = self.s + (self.p-self.s)*.61
        self.bust = self.s + (self.p-self.s)*.23

    def armcurve(self, s):
        return [(self.s, s*self.shoulder[0], -1),
                (self.e, s*self.elbow[0], -5),
                (self.wr, s*self.wrist[0], 11)]

    def legcurve(self, s):
        return [(self.p,s*self.hip[0],-4),(self.k,s*self.knee[0],8),
                (self.a,s*self.ankle[0],0)]
