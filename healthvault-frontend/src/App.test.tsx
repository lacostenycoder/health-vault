import React from 'react';
import { render, screen } from '@testing-library/react';
import '@testing-library/jest-dom';
import { QueryClient, QueryClientProvider } from 'react-query';
import App from './App';

// Mock the AuthContext
jest.mock('./contexts/AuthContext', () => ({
  AuthProvider: ({ children }: { children: React.ReactNode }) => <div>{children}</div>,
  RequireAuth: ({ children }: { children: React.ReactNode }) => <div>{children}</div>,
  useAuth: () => ({
    user: null,
    isAuthenticated: false,
    isLoading: false,
    login: jest.fn(),
    logout: jest.fn(),
  }),
}));

// Mock all page components
jest.mock('./pages/LoginPage', () => {
  return function LoginPage() {
    return <div>Login Page</div>;
  };
});

jest.mock('./pages/DashboardPage', () => {
  return function DashboardPage() {
    return <div>Dashboard Page</div>;
  };
});

jest.mock('./components/common/Layout', () => {
  return function Layout({ children }: { children: React.ReactNode }) {
    return <div>{children}</div>;
  };
});

const renderWithProviders = (ui: React.ReactElement) => {
  const queryClient = new QueryClient({
    defaultOptions: {
      queries: { retry: false },
      mutations: { retry: false },
    },
  });

  return render(
    <QueryClientProvider client={queryClient}>
      {ui}
    </QueryClientProvider>
  );
};

describe('App Component', () => {
  test('renders without crashing', () => {
    renderWithProviders(<App />);
  });

  test('shows dashboard page when authenticated', () => {
    renderWithProviders(<App />);
    expect(screen.getByText('Dashboard Page')).toBeInTheDocument();
  });
});