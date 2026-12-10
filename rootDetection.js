import { NativeModules, Platform } from 'react-native';

/**
 * Checks whether the current Android device is rooted using the native RootCheck module.
 * Detection failures throw explicitly and must never be treated as proof that the device is safe.
 */
export const checkRootStatus = async () => {
  if (Platform.OS !== 'android') {
    return false;
  }

  const { RootCheck } = NativeModules;
  if (!RootCheck || typeof RootCheck.isDeviceRooted !== 'function') {
    throw new Error('RootCheck native module is unavailable.');
  }

  const nativeRooted = await RootCheck.isDeviceRooted();
  return Boolean(nativeRooted);
};
