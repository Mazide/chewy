import { useLayoutEffect, useRef } from 'react';

// A native modal traps focus and handles Escape, but the sheet belongs to the
// simulated phone even when the story is shown on a wide desktop.
export function usePhoneDialog(returnFocus) {
  const dialog = useRef(null);
  useLayoutEffect(() => {
    const element = dialog.current;
    const phone = element.closest('.capture-phone, .sandbox-phone, .study-phone');
    const fit = () => {
      const { left, top, width, height } = phone.getBoundingClientRect();
      Object.assign(element.style, { left: left + 'px', top: top + 'px', width: width + 'px', height: height + 'px' });
    };
    fit();
    element.showModal();
    const observer = new ResizeObserver(fit);
    observer.observe(phone);
    window.addEventListener('resize', fit);
    window.addEventListener('scroll', fit, true);
    return () => {
      window.removeEventListener('scroll', fit, true);
      window.removeEventListener('resize', fit);
      observer.disconnect();
      element.close();
      const target = returnFocus?.isConnected ? returnFocus : phone.querySelector('.record-print');
      target?.focus({ preventScroll: true });
    };
  }, [returnFocus]);
  return dialog;
}
