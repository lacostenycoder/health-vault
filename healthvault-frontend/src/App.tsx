import React from 'react';
import { BrowserRouter as Router, Routes, Route, Navigate } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from 'react-query';
import { ToastContainer } from 'react-toastify';
import { AuthProvider, RequireAuth } from './contexts/AuthContext';
import Layout from './components/common/Layout';
import LoginPage from './pages/LoginPage';
import DashboardPage from './pages/DashboardPage';
import PatientsPage from './pages/PatientsPage';
import PatientDetailPage from './pages/PatientDetailPage';
import AppointmentsPage from './pages/AppointmentsPage';
import EncountersPage from './pages/EncountersPage';
import ObservationsPage from './pages/ObservationsPage';
import ProvidersPage from './pages/ProvidersPage';
import ReportsPage from './pages/ReportsPage';
import SettingsPage from './pages/SettingsPage';

import 'react-toastify/dist/ReactToastify.css';
import './styles/globals.css';

// Create a query client for React Query
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      retry: (failureCount, error: any) => {
        // Don't retry on 401/403 errors
        if (error?.response?.status === 401 || error?.response?.status === 403) {
          return false;
        }
        // Retry up to 2 times for other errors
        return failureCount < 2;
      },
      staleTime: 5 * 60 * 1000, // 5 minutes
      cacheTime: 10 * 60 * 1000, // 10 minutes
    },
  },
});

const App: React.FC = () => {
  return (
    <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <Router>
          <div className="App">
            <Routes>
              {/* Public routes */}
              <Route path="/login" element={<LoginPage />} />
              
              {/* Protected routes */}
              <Route
                path="/"
                element={
                  <RequireAuth>
                    <Layout>
                      <DashboardPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/patients"
                element={
                  <RequireAuth>
                    <Layout>
                      <PatientsPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/patients/:id"
                element={
                  <RequireAuth>
                    <Layout>
                      <PatientDetailPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/appointments"
                element={
                  <RequireAuth>
                    <Layout>
                      <AppointmentsPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/encounters"
                element={
                  <RequireAuth>
                    <Layout>
                      <EncountersPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/observations"
                element={
                  <RequireAuth>
                    <Layout>
                      <ObservationsPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              {/* Admin-only routes */}
              <Route
                path="/providers"
                element={
                  <RequireAuth roles={['administrator']}>
                    <Layout>
                      <ProvidersPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/reports"
                element={
                  <RequireAuth roles={['administrator', 'physician']}>
                    <Layout>
                      <ReportsPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              <Route
                path="/settings"
                element={
                  <RequireAuth roles={['administrator']}>
                    <Layout>
                      <SettingsPage />
                    </Layout>
                  </RequireAuth>
                }
              />
              
              {/* Catch all route */}
              <Route path="*" element={<Navigate to="/" replace />} />
            </Routes>
            
            {/* Toast notifications */}
            <ToastContainer
              position="top-right"
              autoClose={5000}
              hideProgressBar={false}
              newestOnTop={false}
              closeOnClick
              rtl={false}
              pauseOnFocusLoss
              draggable
              pauseOnHover
              theme="light"
            />
          </div>
        </Router>
      </AuthProvider>
    </QueryClientProvider>
  );
};

export default App;