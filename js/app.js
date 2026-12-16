window.Equip = {
  items: window.EQUIPMENT || [],
  cart: Store.get('cart', []),
  history: Store.get('history', []),

  item(id) {
    return this.items.find((item) => item.id === id);
  },

  saveCart() {
    Store.set('cart', this.cart);
    this.count();
  },

  saveHistory() {
    Store.set('history', this.history);
  },

  count() {
    const element = document.getElementById('cartCount');

    if (element) {
      element.textContent = this.cart.reduce(
        (sum, reservation) => sum + reservation.quantity,
        0,
      );
    }
  },

  valid() {
    return (
      this.cart.length > 0 &&
      this.cart.every(
        (reservation) =>
          !Validation.row(reservation, this.item(reservation.id)) &&
          Validation.available(
            reservation,
            this.item(reservation.id),
            this.history,
          ),
      )
    );
  },

  total() {
    return this.cart.reduce(
      (sum, reservation) =>
        sum + Pricing.line(this.item(reservation.id), reservation).total,
      0,
    );
  },
};

document.addEventListener('DOMContentLoaded', () => {
  const menuToggle = document.getElementById('menuToggle');
  const menuPanel = document.getElementById('menuPanel');
  const menuBackdrop = document.getElementById('menuBackdrop');
  const menuClose = document.getElementById('menuClose');

  function show(open) {
    menuPanel.hidden = !open;
    menuBackdrop.hidden = !open;
    menuToggle.setAttribute('aria-expanded', String(open));
    (open ? menuClose : menuToggle).focus();
  }

  menuToggle.addEventListener('click', () => show(menuPanel.hidden));
  menuClose.addEventListener('click', () => show(false));
  menuBackdrop.addEventListener('click', () => show(false));

  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !menuPanel.hidden) {
      show(false);
    }
  });

  const name = location.pathname.split('/').pop() || 'index.html#index';

  menuPanel.querySelectorAll('a').forEach((link) => {
    if (link.getAttribute('href') === name) {
      link.setAttribute('aria-current', 'page');
    }
  });

  if (!Array.isArray(Equip.cart)) {
    Equip.cart = [];
  }

  if (!Array.isArray(Equip.history)) {
    Equip.history = [];
  }

  Equip.cart = Equip.cart.filter(
    (reservation) =>
      Equip.item(reservation.id) &&
      Number.isInteger(reservation.quantity) &&
      reservation.quantity > 0 &&
      typeof reservation.start === 'string' &&
      typeof reservation.end === 'string',
  );

  Equip.saveCart();
  document.dispatchEvent(new Event('equiprent:ready'));
});