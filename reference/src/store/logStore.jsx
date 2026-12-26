/**
 * logStore.js — Global request log via React Context + useReducer.
 * No external dependencies.
 */
import { createContext, useContext, useReducer, useCallback } from 'react';

const LogContext = createContext(null);

const MAX_ENTRIES = 200;

function reducer(state, action) {
  switch (action.type) {
    case 'ADD':
      return [action.entry, ...state].slice(0, MAX_ENTRIES);
    case 'CLEAR':
      return [];
    default:
      return state;
  }
}

export function LogProvider({ children }) {
  const [log, dispatch] = useReducer(reducer, []);

  const addEntry = useCallback((entry) => {
    dispatch({ type: 'ADD', entry: { id: Date.now() + Math.random(), ...entry } });
  }, []);

  const clearLog = useCallback(() => dispatch({ type: 'CLEAR' }), []);

  return (
    <LogContext.Provider value={{ log, addEntry, clearLog }}>
      {children}
    </LogContext.Provider>
  );
}

export function useLog() {
  const ctx = useContext(LogContext);
  if (!ctx) throw new Error('useLog must be used inside <LogProvider>');
  return ctx;
}
